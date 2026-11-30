// The content reports' shared helpers (tools/content/content_report.gd inlines this before each page's script).
'use strict';

const IMG = DATA.img_root || '';
const PAGES = [
	['enemies.html', 'Enemies'],
	['skills.html', 'Skills'],
	['sprites.html', 'Sprites'],
];

function esc(value) {
	return String(value ?? '').replace(/[&<>"']/g, (c) => ({
		'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
	}[c]));
}

// A DCSS drawing at [size] px (pixelated), or '' without a path.
function img(path, size, alt, extra) {
	if (!path) return '';
	return `<img class="px" src="${esc(IMG + path)}" width="${size}" height="${size}" alt="${esc(alt || '')}"`
		+ ` title="${esc(path)}" loading="lazy" ${extra || ''}>`;
}

// A tall drawing (two 32 px halves) at [size] px a half, stacked.
function tallImg(tall, size) {
	if (!tall || tall.length < 2) return '';
	return `<span style="display:inline-flex;flex-direction:column">${img(tall[0], size)}${img(tall[1], size)}</span>`;
}

function fmt(x, digits) {
	const n = Number(x);
	if (!isFinite(n)) return '';
	const d = digits === undefined ? (Number.isInteger(n) ? 0 : 1) : digits;
	return n.toLocaleString('en-US', { maximumFractionDigits: d, minimumFractionDigits: 0 });
}

function pct(x, digits) {
	return fmt(Number(x) * 100, digits === undefined ? 0 : digits) + '%';
}

// "26-39", or "26" when both ends are the same.
function span(lo, hi, digits) {
	return Number(lo) === Number(hi) ? fmt(lo, digits) : `${fmt(lo, digits)}–${fmt(hi, digits)}`;
}

function debounce(fn, ms) {
	let timer = 0;
	return (...args) => {
		clearTimeout(timer);
		timer = setTimeout(() => fn(...args), ms);
	};
}

function store(key, value) {
	try {
		if (value === undefined) return localStorage.getItem('dd-report-' + key);
		localStorage.setItem('dd-report-' + key, value);
	} catch (e) {
		return null;
	}
	return null;
}

function applyTheme(mode) {
	if (mode === 'light' || mode === 'dark') document.documentElement.dataset.theme = mode;
	else delete document.documentElement.dataset.theme;
}
applyTheme(store('theme'));

// The page's header: title, subtitle, the links to the other pages, the theme switch and the summary tiles.
function header(file, title, subtitle, tiles) {
	const nav = PAGES.map(([href, label]) =>
		`<a href="${href}" class="${href === file ? 'here' : ''}">${label}</a>`).join('');
	const tileHtml = (tiles || []).map((t) =>
		`<div class="tile"><div class="v">${esc(t.v)}</div><div class="k">${t.dot
			? `<span class="dot" style="background:${t.dot}"></span>` : ''}${esc(t.k)}</div></div>`).join('');
	return `<header class="top"><div class="wrap">
		<div class="titlebar"><h1>${esc(title)}</h1><span class="sub">${esc(subtitle)}</span>
		<nav class="pages">${nav}<button class="btn" id="theme" title="Theme: auto, light, dark">◐</button></nav></div>
		${tileHtml ? `<div class="tiles">${tileHtml}</div>` : ''}
		<div id="tabs-slot"></div>
	</div></header>`;
}

function wireTheme() {
	const button = document.getElementById('theme');
	if (!button) return;
	button.addEventListener('click', () => {
		const order = [null, 'light', 'dark'];
		const now = store('theme');
		const next = order[(order.indexOf(now === 'light' || now === 'dark' ? now : null) + 1) % order.length];
		store('theme', next || 'auto');
		applyTheme(next);
	});
}

// A group of toggle chips: [items] of {key, label, n, dot}; [state] a Set of the keys on (empty = all).
function chips(label, items, state, onChange) {
	const box = document.createElement('div');
	box.className = 'group';
	box.innerHTML = (label ? `<span class="lbl">${esc(label)}</span>` : '') + items.map((it) =>
		`<button class="chip${state.has(it.key) ? ' on' : ''}" data-key="${esc(it.key)}">`
		+ `${it.dot ? `<span class="dot" style="background:${it.dot}"></span>` : ''}${esc(it.label)}`
		+ `${it.n !== undefined ? ` <span class="n">${esc(it.n)}</span>` : ''}</button>`).join('');
	box.addEventListener('click', (ev) => {
		const button = ev.target.closest('.chip');
		if (!button) return;
		const key = button.dataset.key;
		if (state.has(key)) state.delete(key);
		else state.add(key);
		button.classList.toggle('on', state.has(key));
		onChange();
	});
	return box;
}

function select(label, options, value, onChange) {
	const box = document.createElement('label');
	box.className = 'group';
	box.innerHTML = `<span class="lbl">${esc(label)}</span><select>${options.map(([v, text]) =>
		`<option value="${esc(v)}"${v === value ? ' selected' : ''}>${esc(text)}</option>`).join('')}</select>`;
	box.querySelector('select').addEventListener('change', (ev) => onChange(ev.target.value));
	return box;
}

function searchBox(placeholder, value, onChange) {
	const input = document.createElement('input');
	input.type = 'search';
	input.placeholder = placeholder;
	input.value = value || '';
	input.addEventListener('input', debounce(() => onChange(input.value.trim().toLowerCase()), 120));
	return input;
}

// The target named after the page's '#' (an id or a path), or ''.
function hashTarget() {
	try {
		return decodeURIComponent(location.hash.slice(1));
	} catch (e) {
		return '';
	}
}

// Opens and highlights the row with [id], scrolled into view.
function reveal(id) {
	const row = document.getElementById(id);
	if (!row) return false;
	if (row.tagName === 'DETAILS') row.open = true;
	row.scrollIntoView({ block: 'center' });
	// The rows above render lazily (content-visibility) and change height: scroll again once they have.
	setTimeout(() => row.scrollIntoView({ block: 'center' }), 150);
	setTimeout(() => row.scrollIntoView({ block: 'center' }), 600);
	row.classList.remove('flash');
	void row.offsetWidth;
	row.classList.add('flash');
	return true;
}

function footer(text) {
	return `<footer><div class="wrap">${esc(text)} Generated ${esc(DATA.generated)} by `
		+ `tools/content/content_report.tscn from the game's loaded content. Drawings: Dungeon Crawl Stone Soup tiles `
		+ `(CC0).</div></footer>`;
}

function rankColor(rank) {
	return `var(--rank-${rank || 'standard'})`;
}
