const aircraft = [
  { id: 'HL8088', callsign: 'KAL 082', airline: 'Korean Air · Boeing 787-9', x: 568, y: 172, altitude: 34000, speed: 482, heading: 72, vertical: 0, country: '대한민국', squawk: '2351', airborne: true, trail: [[470,235],[495,219],[520,203],[545,187],[568,172]] },
  { id: 'HL7634', callsign: 'AAR 231', airline: 'Asiana Airlines · Airbus A330', x: 410, y: 215, altitude: 36000, speed: 461, heading: 118, vertical: -64, country: '대한민국', squawk: '6412', airborne: true, trail: [[332,169],[353,181],[373,192],[392,204],[410,215]] },
  { id: 'HL8512', callsign: 'JJA 517', airline: 'Jeju Air · Boeing 737-800', x: 603, y: 329, altitude: 28000, speed: 438, heading: 188, vertical: 0, country: '대한민국', squawk: '1200', airborne: true, trail: [[625,255],[620,277],[615,296],[609,312],[603,329]] },
  { id: 'JA873A', callsign: 'ANA 865', airline: 'All Nippon Airways · Boeing 787', x: 735, y: 208, altitude: 39000, speed: 493, heading: 254, vertical: 0, country: '일본', squawk: '4321', airborne: true, trail: [[810,193],[790,197],[771,200],[752,204],[735,208]] },
  { id: 'HL8321', callsign: 'KAL 116', airline: 'Korean Air · Airbus A330', x: 303, y: 333, altitude: 31000, speed: 455, heading: 95, vertical: 128, country: '대한민국', squawk: '1764', airborne: true, trail: [[237,370],[252,360],[269,350],[286,341],[303,333]] },
  { id: 'HL7210', callsign: 'GND 014', airline: '김포공항 · 지상 이동', x: 472, y: 124, altitude: 0, speed: 12, heading: 310, vertical: 0, country: '대한민국', squawk: '2000', airborne: false, trail: [] },
];

const layer = document.querySelector('#aircraft-layer');
const paths = document.querySelector('#flight-paths');
const search = document.querySelector('#aircraft-search');
const detail = document.querySelector('#detail-content');
const timeSlider = document.querySelector('#timeline');
const playButton = document.querySelector('#play-toggle');
let selectedId = 'HL8088';
let filter = 'all';
let playing = false;
let zoom = 1;
let lastFrame = 0;
let frameId;

const formatCoordinate = (value, direction) => `${Math.abs(value).toFixed(3)}° ${direction}`;

function visibleAircraft() {
  const query = search.value.trim().toLowerCase();
  return aircraft.filter((plane) => {
    const matchesFilter = filter === 'all' || (filter === 'airborne' && plane.airborne) || (filter === 'ground' && !plane.airborne);
    return matchesFilter && `${plane.id} ${plane.callsign} ${plane.airline}`.toLowerCase().includes(query);
  });
}

function drawAircraft() {
  const visible = visibleAircraft();
  layer.innerHTML = visible.map((plane) => {
    const selected = plane.id === selectedId;
    const className = `flight-target${selected ? ' selected' : ''}${plane.airborne ? '' : ' ground'}`;
    return `<g class="${className}" data-id="${plane.id}" transform="translate(${plane.x} ${plane.y})" tabindex="0" role="button" aria-label="${plane.callsign} 항공기 선택"><circle class="halo" r="13"/><circle class="point" r="4.2"/><path d="M-2 0 0-12 2 0 0 3Z" fill="#d7fff5" transform="rotate(${plane.heading})"/><text class="callout" x="10" y="-9">${plane.callsign}</text></g>`;
  }).join('');
  paths.innerHTML = visible.filter((plane) => plane.trail.length > 1).map((plane) => {
    const points = plane.trail.map(([x, y]) => `${x},${y}`).join(' ');
    return `<polyline class="flight-trail${plane.id === selectedId ? ' selected' : ''}" points="${points}"/>`;
  }).join('');
  layer.querySelectorAll('.flight-target').forEach((target) => {
    target.addEventListener('click', () => selectAircraft(target.dataset.id));
    target.addEventListener('keydown', (event) => {
      if (event.key === 'Enter' || event.key === ' ') selectAircraft(target.dataset.id);
    });
  });
  document.querySelector('#aircraft-count').innerHTML = `${String(visible.length).padStart(2, '0')} <small>대</small>`;
  document.querySelector('#airborne-count').innerHTML = `${String(visible.filter((plane) => plane.airborne).length).padStart(2, '0')} <small>대</small>`;
  if (!visible.some((plane) => plane.id === selectedId) && visible.length) selectedId = visible[0].id;
  if (visible.length) renderDetails(aircraft.find((plane) => plane.id === selectedId));
  else detail.innerHTML = '<div class="empty-detail">조건에 맞는 항공기가 없습니다.<br>검색어나 필터를 바꿔 보세요.</div>';
  updateSelectionStyle();
}

function updateSelectionStyle() {
  layer.querySelectorAll('.flight-target').forEach((target) => target.classList.toggle('selected', target.dataset.id === selectedId));
  paths.querySelectorAll('.flight-trail').forEach((path) => {
    const plane = aircraft.find((entry) => path.getAttribute('points') === entry.trail.map(([x,y]) => `${x},${y}`).join(' '));
    path.classList.toggle('selected', plane?.id === selectedId);
  });
}

function selectAircraft(id) {
  selectedId = id;
  renderDetails(aircraft.find((plane) => plane.id === id));
  updateSelectionStyle();
}

function renderDetails(plane) {
  if (!plane) return;
  const latitude = 37.566 + ((590 - plane.y) / 590) * 8;
  const longitude = 124 + (plane.x / 1000) * 8;
  const status = plane.airborne ? '<span class="flight-status"><i></i> 비행 중</span>' : '<span class="flight-status ground"><i></i> 지상</span>';
  detail.innerHTML = `
    <div class="detail-top"><div class="flight-title-row"><strong class="flight-callsign">${plane.callsign}</strong>${status}</div><div class="flight-airline">${plane.airline}</div><div class="icao-line"><span class="aircraft-glyph">✈</span><span>${plane.id}</span><span>·</span><span>${plane.country}</span></div></div>
    <div class="detail-section"><h3 class="section-label">POSITION / MOTION</h3><div class="data-grid">
      <div class="data-cell"><span>위도</span><strong>${formatCoordinate(latitude, 'N')}</strong></div><div class="data-cell"><span>경도</span><strong>${formatCoordinate(longitude, 'E')}</strong></div>
      <div class="data-cell"><span>고도</span><strong>${plane.altitude.toLocaleString()} <em>ft</em></strong></div><div class="data-cell"><span>대지 속도</span><strong>${plane.speed} <em>kt</em></strong></div>
      <div class="data-cell"><span>수직 속도</span><strong>${plane.vertical > 0 ? '+' : ''}${plane.vertical} <em>ft/min</em></strong></div><div class="data-cell"><span>스쿼크</span><strong>${plane.squawk}</strong></div>
    </div></div>
    <div class="detail-section"><h3 class="section-label">HEADING</h3><div class="heading-compass"><span class="compass-label">N</span><span class="compass-needle" style="transform:rotate(${plane.heading}deg)">▲</span></div><div class="compass-value">${String(plane.heading).padStart(3,'0')}° <span style="color:#718a95">방위</span></div></div>
    <div class="detail-bottom"><strong>시안 항적 정보</strong>관측 시각 14:32:18 KST<br>표시 정보는 화면 구성 확인용 샘플입니다.</div>`;
}

function updateTimeline() {
  const seconds = Number(timeSlider.value);
  const startSeconds = (14 * 60 + 32) * 60 + 18;
  const total = startSeconds + seconds;
  const hours = Math.floor(total / 3600) % 24;
  const minutes = Math.floor((total % 3600) / 60);
  const secs = total % 60;
  const formatted = [hours, minutes, secs].map((part) => String(part).padStart(2, '0')).join(':');
  document.querySelector('#timeline-current').textContent = formatted;
  document.querySelector('#header-time').innerHTML = `${formatted} <small>KST</small>`;
  timeSlider.style.setProperty('--progress', `${(seconds / Number(timeSlider.max)) * 100}%`);
  document.querySelector('.map-age').innerHTML = '<i></i> 재생 시안';
}

function animate(timestamp) {
  if (!playing) return;
  if (timestamp - lastFrame > 150) {
    const step = Number(document.querySelector('#playback-speed').value);
    timeSlider.value = String((Number(timeSlider.value) + step) % Number(timeSlider.max));
    updateTimeline();
    lastFrame = timestamp;
  }
  frameId = requestAnimationFrame(animate);
}

function togglePlayback() {
  playing = !playing;
  playButton.classList.toggle('playing', playing);
  playButton.setAttribute('aria-label', playing ? '일시 정지' : '재생');
  playButton.innerHTML = playing ? '<svg viewBox="0 0 24 24"><path d="M8 5v14M16 5v14"/></svg>' : '<svg viewBox="0 0 24 24"><path d="m8 5 12 7-12 7z"/></svg>';
  if (playing) {
    lastFrame = 0;
    frameId = requestAnimationFrame(animate);
  } else cancelAnimationFrame(frameId);
}

search.addEventListener('input', drawAircraft);
document.querySelectorAll('.filter-button').forEach((button) => button.addEventListener('click', () => {
  filter = button.dataset.filter;
  document.querySelectorAll('.filter-button').forEach((item) => item.classList.toggle('selected', item === button));
  drawAircraft();
}));
timeSlider.addEventListener('input', updateTimeline);
playButton.addEventListener('click', togglePlayback);
document.querySelector('#step-back').addEventListener('click', () => { timeSlider.value = String(Math.max(0, Number(timeSlider.value) - 10)); updateTimeline(); });
document.querySelector('#step-forward').addEventListener('click', () => { timeSlider.value = String(Math.min(Number(timeSlider.max), Number(timeSlider.value) + 10)); updateTimeline(); });
document.querySelector('#zoom-in').addEventListener('click', () => { zoom = Math.min(1.4, zoom + .1); document.querySelector('#radar-map').setAttribute('viewBox', `${(1000 - 1000 / zoom) / 2} ${(590 - 590 / zoom) / 2} ${1000 / zoom} ${590 / zoom}`); });
document.querySelector('#zoom-out').addEventListener('click', () => { zoom = Math.max(1, zoom - .1); document.querySelector('#radar-map').setAttribute('viewBox', `${(1000 - 1000 / zoom) / 2} ${(590 - 590 / zoom) / 2} ${1000 / zoom} ${590 / zoom}`); });
document.addEventListener('keydown', (event) => { if (event.key === '/' && !['INPUT', 'TEXTAREA'].includes(document.activeElement.tagName)) { event.preventDefault(); search.focus(); } });

async function refreshForFileChanges(version) {
  try {
    const response = await fetch('/version', { cache: 'no-store' });
    const latest = await response.text();
    if (version && latest !== version) location.reload();
    else setTimeout(() => refreshForFileChanges(latest), 800);
  } catch {
    setTimeout(() => refreshForFileChanges(version), 1200);
  }
}

drawAircraft();
updateTimeline();
refreshForFileChanges();
