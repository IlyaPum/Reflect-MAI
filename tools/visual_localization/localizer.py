import json
from pathlib import Path

import onnxruntime
import numpy as np
from PIL import Image, ImageOps

import config

class Localizer:
    def __init__(self):
        if not Path(config.ARTIFACTS_DIR).exists():
            raise FileNotFoundError(f"artifacts not found {config.ARTIFACTS_DIR}")

        if not Path(config.MODEL_PATH).exists():
            raise FileNotFoundError(f"model not found {config.MODEL_PATH}")

        if not Path(config.EMBEDDINGS_PATH).exists():
            raise FileNotFoundError(f"embedding not found {config.EMBEDDINGS_PATH}")

        if not Path(config.DATABASE_PATH).exists():
            raise FileNotFoundError(f"database not found {config.DATABASE_PATH}")


        self.session = onnxruntime.InferenceSession(
            config.MODEL_PATH,
            providers=["CPUExecutionProvider"],
        )

        self.input_name = self.session.get_inputs()[0].name
        self.output_name = config.OUTPUT_NAME

        out_shape = self.session.get_outputs()[0].shape
        if out_shape[-1] != config.EXPECTED_DIM:
            raise ValueError(
                f"Expected output dimension {config.EXPECTED_DIM}, got {out_shape[-1]}. "
                f"Wrong model file provided."
            )

        self.embeddings = np.load(config.EMBEDDINGS_PATH)

        if self.embeddings.ndim != 2:
            raise ValueError(
                f"embeddings must be 2D (N, 384), "
                f"but got shape {self.embeddings.shape}"
            )

        if self.embeddings.shape[1] != config.EXPECTED_DIM:
            raise ValueError(
                f"Expected embedding dimension {config.EXPECTED_DIM}, got {self.embeddings.shape[1]}. "
                f"Database built with a different model — re-run build_database.py."
            )

        self.embeddings = self.embeddings.astype(np.float32)


        with open(config.DATABASE_PATH, "r", encoding="utf-8") as file:
            database = json.load(file)

        self.records = database["records"]

        n_embeddings = self.embeddings.shape[0]
        n_records = len(self.records)

        if n_embeddings != n_records:
            raise ValueError(
                f"Embeddings count ({n_embeddings}) != records count ({n_records}). "
                f"Corrupted database — re-run build_database.py."

            )

        self._ready = True

    def localize(self, image_path):
        tensor = self._preprocess(image_path)
        vector = self._embed(tensor)
        top_k = self._search(vector)
        result = self._decide(top_k)
        return result

    @staticmethod
    def _preprocess(image_path):
        img = Image.open(image_path)
        img = ImageOps.exif_transpose(img)
        img = img.convert("RGB")
        img = img.resize(config.INPUT_SIZE, Image.Resampling.BICUBIC)
        arr = np.asarray(img).astype(np.float32) / 255.0
        arr = (arr - np.array(config.IMAGENET_MEAN)) / np.array(config.IMAGENET_STD)
        arr = arr.transpose(2, 0, 1)
        return np.expand_dims(arr, 0).astype(np.float32)

    def _embed(self, tensor):
        outputs = self.session.run([self.output_name], {self.input_name: tensor})
        cls = outputs[0][0, 0, :]
        cls = cls / np.linalg.norm(cls)
        return cls.astype(np.float32)

    def _search(self, vector):
        similarities = self.embeddings @ vector

        top_k_idx = np.argsort(similarities)[::-1][:config.TOP_K]

        return [(int(i), float(similarities[i])) for i in top_k_idx]

    @staticmethod
    def haversine_m(lat1, lon1, lat2, lon2):
        """Расстояние между двумя точками WGS84 в метрах."""
        R = 6371000.0
        p1, p2 = np.radians(lat1), np.radians(lat2)
        dp = np.radians(lat2 - lat1)
        dl = np.radians(lon2 - lon1)
        a = np.sin(dp / 2) ** 2 + np.cos(p1) * np.cos(p2) * np.sin(dl / 2) ** 2
        return 2 * R * np.arcsin(np.sqrt(a))

    def _decide(self, top_k: list[tuple[int, float]]) -> dict:
        if not top_k:
            return {"status": "no_match", "reason": "empty_database"}

        best_idx, best_sim = top_k[0]

        if best_sim < config.SIM_THRESHOLD:
            return {"status": "no_match", "reason": "weak_match"}

        # ---- 2. Неоднозначность ----
        # Все кандидаты, чьё сходство «почти как у лучшего»
        close = [
            (idx, sim) for idx, sim in top_k
            if sim >= best_sim - config.AMBIGUITY_GAP
        ]

        if len(close) > 1:
            coords = [
                (self.records[idx]["lat"], self.records[idx]["lon"])
                for idx, _ in close
            ]
            max_dist = 0.0
            for i in range(len(coords)):
                for j in range(i + 1, len(coords)):
                    d = self.haversine_m(*coords[i], *coords[j])
                    if d > max_dist:
                        max_dist = d

            if max_dist > config.AMBIGUITY_DIST_M:
                return {"status": "no_match", "reason": "ambiguous"}

        best = self.records[best_idx]
        return {
            "status": "ok",
            "lat": float(best["lat"]),
            "lon": float(best["lon"]),
        }
