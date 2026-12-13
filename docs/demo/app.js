const DEMO_POINT = [55.810961, 37.500720];
const BOUNDS = [
  [55.80574035399517, 37.490725100400695],
  [55.814939102516085, 37.50709489959931],
];
const screens = ['welcome', 'map-screen', 'camera-screen', 'analysis-screen'];

let map;
let marker;
let selectedPhotoUrl;

function show(id) {
  for (const name of screens) {
    document.getElementById(name).classList.toggle('active', name === id);
  }
  if (id === 'map-screen') setTimeout(() => map.invalidateSize(), 50);
}

function initMap() {
  map = L.map('map', {
    zoomControl: false,
    attributionControl: false,
    minZoom: 15,
    maxZoom: 20,
    zoomSnap: 0.25,
  });
  L.imageOverlay('../../app/assets/mai/mai.webp', BOUNDS).addTo(map);
  map.setView(DEMO_POINT, 16.9);
}

function showResult() {
  show('map-screen');
  setTimeout(() => {
    map.flyTo(DEMO_POINT, 18.3, { animate: true, duration: 1.5, easeLinearity: 0.2 });
  }, 250);

  setTimeout(() => {
    if (marker) marker.remove();
    marker = L.marker(DEMO_POINT, {
      icon: L.divIcon({
        className: '',
        html: '<div class="location-pin"></div>',
        iconSize: [42, 42],
        iconAnchor: [21, 21],
      }),
    }).addTo(map);
    document.getElementById('map-bottom').classList.add('result');
    document.getElementById('map-eyebrow').textContent = 'ПОЗИЦИЯ ОПРЕДЕЛЕНА';
    document.getElementById('map-title').textContent = 'Третий корпус МАИ';
    document.getElementById('map-subtitle').textContent = '55.810961, 37.500720 · по фотографии';
    document.getElementById('photo-action').firstChild.textContent = 'Другое фото ';
  }, 1250);
}

function analyze() {
  for (const id of ['step-1', 'step-2', 'step-3']) {
    document.getElementById(id).classList.remove('done');
  }
  const progress = document.querySelector('.progress span');
  progress.style.animation = 'none';
  void progress.offsetWidth;
  progress.style.animation = '';
  show('analysis-screen');
  ['step-1', 'step-2', 'step-3'].forEach((id, i) => {
    setTimeout(() => document.getElementById(id).classList.add('done'), 650 + i * 850);
  });
  setTimeout(showResult, 3400);
}

document.getElementById('open-map').onclick = () => show('map-screen');
document.getElementById('photo-action').onclick = () => show('camera-screen');
document.getElementById('camera-back').onclick = () => show('map-screen');
document.getElementById('zoom-in').onclick = () => map.zoomIn();
document.getElementById('zoom-out').onclick = () => map.zoomOut();
document.getElementById('photo-input').onchange = event => {
  const file = event.target.files?.[0];
  if (!file) return;
  if (selectedPhotoUrl) URL.revokeObjectURL(selectedPhotoUrl);
  selectedPhotoUrl = URL.createObjectURL(file);
  const preview = new Image();
  preview.onload = () => {
    document.getElementById('camera-image').style.backgroundImage = `url("${selectedPhotoUrl}")`;
    setTimeout(analyze, 1300);
  };
  preview.onerror = analyze;
  preview.src = selectedPhotoUrl;
  event.target.value = '';
};

initMap();
if ('serviceWorker' in navigator) navigator.serviceWorker.register('sw.js').catch(() => {});
