from pathlib import Path
import numpy as np
from PIL import Image, ImageOps
import json

import config
import exifread
import onnxruntime

class DataBuilder:
    def __init__(self):

        self.ALLOWED_EXTENSIONS = {".jpg", ".jpeg"}

        self.database_path = config.DATABASE_PATH
        self.photos_path = str(config.BASE_DIR / "data" / "photos")

        self.session = onnxruntime.InferenceSession(
            config.MODEL_PATH,
            providers=["CPUExecutionProvider"],
        )

        self.input_name = self.session.get_inputs()[0].name
        self.output_name = config.OUTPUT_NAME

    def run(self):
        embeddings = []
        records = []

        folder = Path(self.photos_path)
        files = [p for p in sorted(folder.iterdir()) if p.is_file()]
        for file in files:
            if file.suffix not in self.ALLOWED_EXTENSIONS:
                continue

            with open(file, "rb") as f:
                tags = exifread.process_file(f, details=False)

            lat_tag = tags.get("GPS GPSLatitude")
            lat_ref = tags.get("GPS GPSLatitudeRef")
            lon_tag = tags.get("GPS GPSLongitude")
            lon_ref = tags.get("GPS GPSLongitudeRef")

            if not (lat_tag and lat_ref and lon_tag and lon_ref):
                print(file.name)
                continue

            lat = self._to_deg(lat_tag.values)
            if lat_ref.values[0] == "S":
                lat = -lat

            lon = self._to_deg(lon_tag.values)
            if lon_ref.values[0] == "W":
                lon = -lon

            dt = tags.get("EXIF DateTimeOriginal")

            records.append({
                "photo_id": str(file.stem),
                "session_id": str(dt) if dt is not None else "unknown",
                "lat": lat,
                "lon": lon,
                "gps_reliable": True,
                "file": str(file.relative_to(config.BASE_DIR))
            })

            embeddings.append(self._give_emb(file))

        embeddings = np.stack(embeddings).astype(np.float32)
        np.save(config.EMBEDDINGS_PATH, embeddings)

        output_data = {
            "model": config.MODEL_NAME,
            "dim": config.EXPECTED_DIM,
            "count": len(records),
            "records": records
        }
        with open(config.DATABASE_PATH, "w", encoding="utf-8") as f:
            json.dump(output_data, f, ensure_ascii=False, indent=2)


    def _give_emb(self, image_path):
        img = Image.open(image_path)
        img = ImageOps.exif_transpose(img)
        img = img.convert("RGB")
        img = img.resize(config.INPUT_SIZE, Image.Resampling.BICUBIC)
        arr = np.asarray(img).astype(np.float32) / 255.0
        arr = (arr - np.array(config.IMAGENET_MEAN)) / np.array(config.IMAGENET_STD)
        arr = arr.transpose(2, 0, 1)
        return self._embed(np.expand_dims(arr, 0).astype(np.float32))

    def _embed(self, tensor):
        outputs = self.session.run([self.output_name], {self.input_name: tensor})
        cls = outputs[0][0, 0, :]
        cls = cls / np.linalg.norm(cls)
        return cls.astype(np.float32)

    @staticmethod
    def _to_deg(values) -> float:
        d = float(values[0].num) / float(values[0].den)
        m = float(values[1].num) / float(values[1].den)
        s = float(values[2].num) / float(values[2].den)
        return d + (m / 60.0) + (s / 3600.0)
