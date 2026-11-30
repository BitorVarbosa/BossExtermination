// The sprites page: every DCSS drawing under assets/dcss, used or not, and where the game uses it.
'use strict';

const SPRITES = DATA.sprites.map((row, i) => ({
	i, path: row[0], status: row[1], group: row[2], uses: row[3],
	dir: row[0].includes('/') ? row[0].slice(0, row[0].lastIndexOf('/')) : '(root)',
	file: row[0].slice(row[0].lastIndexOf('/') + 1),
}));
const GROUPS = DATA.groups || {};
const STATUS = [
	{ key: '0', label: 'Used', color: 'var(--ok)', soft: 'var(--ok-soft)' },
	{ key: '1', label: 'Unused', color: 'var(--warn)', soft: 'var(--warn-soft)' },
	{ key: '2', label: 'Excluded', color: 'var(--off)', soft: 'var(--off-soft)' },
];
const BY_PATH = new Map(SPRITES.map((s) => [s.path, s]));

// A use's kind word, from the class of the content naming the sprite (or a script line).
function useKind(u) {
	const [cls, , id] = u;
	if (cls === 'EntityTemplate' || cls === 'EntityKindDef') {
		const bare = String(id).replace(/^kind\./, '');
		if (bare.startsWith('enemy.') || (cls === 'EntityKindDef' && !bare.startsWith('deco_') && !bare.startsWith('pet')
			&& BY_ENEMY_KIND.has(id))) return 'Enemy';
		if (bare.startsWith('deco') || bare.startsWith('deco_')) return 'Decoration';
		if (bare.startsWith('petform.') || bare.startsWith('pet')) return 'Pet';
		if (bare.startsWith('prop.')) return 'Prop';
		return cls === 'EntityKindDef' ? 'Kind' : 'Entity';
	}
	return {
		SkillDef: 'Skill', ItemDef: 'Item', ConditionDef: 'Condition', ElementDef: 'Element', BiomeTiles: 'Biome',
		BiomeDef: 'Biome', BodyDef: 'Body', ChampionNameDef: 'Champion form', ChampionPowerDef: 'Champion power',
		PropertyDef: 'Smith property', HeroClassDef: 'Class', CompanionArchetypeDef: 'Guild member', FeatDef: 'Feat',
		TrapDef: 'Trap', HallRoomDef: 'Hall', Script: 'UI code', 'Projectile set': 'Projectile frames',
		GoldWardPassive: 'Passive', DungeonRunConfig: 'Run rules', ColosseumRules: 'Colosseum', LibraryRules: 'Library',
		SmithRules: 'Smith', File: 'File',
	}[cls] || cls;
}
// The enemy kinds' ids (kind.<name> of an enemy.<name>), so a kind's portrait reads as an enemy's.
const BY_ENEMY_KIND = new Set();
for (const s of SPRITES) {
	for (const u of s.uses) {
		if (u[0] === 'EntityTemplate' && String(u[2]).startsWith('enemy.')) BY_ENEMY_KIND.add('kind.' + u[2].slice(6));
	}
}
for (const s of SPRITES) {
	s.kinds = [...new Set(s.uses.map(useKind))];
	s.text = (s.path + ' ' + s.group + ' ' + s.uses.map((u) => u.join(' ')).join(' ')).toLowerCase();
}

const totals = [0, 0, 0];
for (const s of SPRITES) totals[s.status] += 1;
const usable = SPRITES.length - totals[2];
const KIND_COUNTS = {};
for (const s of SPRITES) for (const k of s.kinds) KIND_COUNTS[k] = (KIND_COUNTS[k] || 0) + 1;

const state = { tab: 'browse', q: '', status: new Set(), folder: '', kind: '', group: '', view: store('view') || 'grid',
	selected: -1 };

document.getElementById('app').innerHTML = header('sprites.html', 'Sprite Usage',
	'Every DCSS drawing in assets/dcss: used by the game or not, and where', [
		{ v: fmt(SPRITES.length), k: 'sprites' },
		{ v: fmt(totals[0]), k: 'used', dot: STATUS[0].color },
		{ v: fmt(totals[1]), k: 'unused (usable)', dot: STATUS[1].color },
		{ v: fmt(totals[2]), k: 'excluded', dot: STATUS[2].color },
		{ v: pct(totals[0] / usable, 1), k: 'of usable used' },
		{ v: pct(totals[0] / SPRITES.length, 1), k: 'of all used' },
	])
	+ `<div class="toolbar"><div class="wrap" id="tools"></div></div>
	<main><div class="wrap" id="main"></div></main><aside id="drawer" hidden></aside>`
	+ footer('Used, unused and excluded follow tools/content/sprite_census.gd (the coverage report): a sprite is used when a '
		+ 'game file names its path; excluded sprites are the groups of sprite_exclusions.txt and superseded twins.');
wireTheme();

const style = document.createElement('style');
style.textContent = `
	.grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(84px, 1fr)); gap: 6px; }
	.spr { background: var(--surface); border: 1px solid var(--border); border-radius: 6px; padding: 6px 4px 4px;
		display: flex; flex-direction: column; align-items: center; gap: 3px; cursor: pointer; font: inherit;
		color: var(--text); min-width: 0; border-bottom: 3px solid var(--sc); }
	.spr:hover { border-color: var(--accent); border-bottom-color: var(--sc); }
	.spr.sel { outline: 2px solid var(--accent); outline-offset: 1px; }
	.spr.s2 img { opacity: 0.55; }
	.spr .fn { font-size: 10.5px; color: var(--muted); max-width: 100%; overflow: hidden; text-overflow: ellipsis;
		white-space: nowrap; }
	.spr .uk { font-size: 10px; color: var(--faint); max-width: 100%; overflow: hidden; text-overflow: ellipsis;
		white-space: nowrap; }
	.fsec { content-visibility: auto; contain-intrinsic-size: auto 300px; }
	.fsec h3 { font-size: 14px; font-family: var(--mono); }
	.lrow { display: grid; grid-template-columns: 40px minmax(200px, 1.2fr) 100px minmax(200px, 2fr); gap: 10px;
		align-items: center; padding: 6px 10px; background: var(--surface); border: 1px solid var(--border);
		border-radius: 6px; cursor: pointer; border-left: 3px solid var(--sc); }
	.lrow:hover { border-color: var(--accent); border-left-color: var(--sc); }
	.lrow.sel { outline: 2px solid var(--accent); }
	.lrow .path { font-family: var(--mono); font-size: 12px; word-break: break-all; }
	@media (max-width: 720px) { .lrow { grid-template-columns: 40px 1fr; } .lrow .st, .lrow .us { grid-column: 2; } }
	#drawer { position: fixed; top: 0; right: 0; bottom: 0; width: 380px; max-width: 100%; z-index: 10;
		background: var(--surface); border-left: 1px solid var(--border); box-shadow: var(--shadow); overflow-y: auto;
		padding: 16px; }
	#drawer .close { float: right; }
	#drawer .big { display: flex; justify-content: center; margin: 8px 0 12px; }
	#drawer .path { font-family: var(--mono); font-size: 12.5px; word-break: break-all; }
	#drawer .use { padding: 6px 0; border-bottom: 1px solid var(--border); font-size: 13px; }
	#drawer .use:last-child { border-bottom: none; }
	@media (max-width: 720px) { #drawer { top: auto; height: 60vh; width: 100%; border-left: none;
		border-top: 1px solid var(--border); } }
	.bar { display: flex; height: 10px; border-radius: 3px; overflow: hidden; background: var(--surface-3); min-width: 120px; }
	.bar > span { display: block; height: 100%; }
`;
document.head.appendChild(style);

function statusOf(s) {
	return STATUS[s.status];
}

function useLine(u) {
	const kind = useKind(u);
	const [cls, name, id, prop] = u;
	if (cls === 'Script') return `<b>${esc(kind)}</b> · <span class="id">${esc(name)}</span><div class="id">${esc(prop)}</div>`;
	let label = esc(name);
	if (String(id).startsWith('enemy.')) label = `<a href="enemies.html#${esc(id)}">${esc(name)}</a>`;
	else if (cls === 'SkillDef') label = `<a href="skills.html#${esc(id)}">${esc(name)}</a>`;
	else if (cls === 'ChampionNameDef') label = `<a href="enemies.html#${esc(id)}">${esc(name)}</a>`;
	return `<b>${esc(kind)}</b> · ${label}${id && id !== name ? ` <span class="id">${esc(id)}</span>` : ''}`
		+ (prop ? `<div class="small muted">${esc(prop)}</div>` : '');
}

// --- the browse tab ------------------------------------------------------------------------------------------------

function filtered() {
	const q = state.q;
	return SPRITES.filter((s) => (!state.status.size || state.status.has(String(s.status)))
		&& (!state.folder || s.path.startsWith(state.folder + '/'))
		&& (!state.kind || s.kinds.includes(state.kind))
		&& (!state.group || s.group === state.group)
		&& (!q || s.text.includes(q)));
}

function cardHtml(s) {
	const st = statusOf(s);
	const sub = s.status === 0 ? s.kinds.join(', ') : (s.status === 2 ? s.group : 'unused');
	return `<button class="spr s${s.status}${state.selected === s.i ? ' sel' : ''}" data-i="${s.i}" style="--sc:${st.color}"
		title="${esc(s.path)}">${img(s.path, 32)}<span class="fn">${esc(s.file.replace(/\.png$/, ''))}</span>
		<span class="uk">${esc(sub)}</span></button>`;
}

function listRowHtml(s) {
	const st = statusOf(s);
	const uses = s.uses.slice(0, 3).map((u) => `<div class="small">${esc(useKind(u))} · ${esc(u[1])}${u[3]
		? ` <span class="muted">(${esc(u[3])})</span>` : ''}</div>`).join('') + (s.uses.length > 3
		? `<div class="small muted">+${s.uses.length - 3} more</div>` : '');
	return `<div class="lrow${state.selected === s.i ? ' sel' : ''}" data-i="${s.i}" style="--sc:${st.color}">
		${img(s.path, 32)}<span class="path">${esc(s.path)}</span>
		<span class="st"><span class="badge" style="color:${st.color}">${st.label}</span>${s.group
			? `<div class="small muted">${esc(s.group)}</div>` : ''}</span>
		<span class="us">${uses || '<span class="muted small">—</span>'}</span></div>`;
}

function renderBrowse() {
	const list = filtered();
	document.getElementById('count').textContent = `${fmt(list.length)} of ${fmt(SPRITES.length)}`;
	const main = document.getElementById('main');
	if (!list.length) {
		main.innerHTML = '<div class="empty">No sprite matches these filters.</div>';
		return;
	}
	const byDir = new Map();
	for (const s of list) {
		if (!byDir.has(s.dir)) byDir.set(s.dir, []);
		byDir.get(s.dir).push(s);
	}
	const parts = [];
	for (const [dir, items] of [...byDir].sort((a, b) => a[0].localeCompare(b[0]))) {
		const used = items.filter((s) => s.status === 0).length;
		const inner = state.view === 'grid'
			? `<div class="grid">${items.map(cardHtml).join('')}</div>`
			: `<div class="list">${items.map(listRowHtml).join('')}</div>`;
		parts.push(`<section class="fsec"><div class="section-h"><h3>${esc(dir)}</h3>
			<span class="muted">${items.length} shown · ${used} used</span></div>${inner}</section>`);
	}
	main.innerHTML = parts.join('');
}

function browseTools() {
	const tools = document.getElementById('tools');
	tools.innerHTML = '';
	tools.appendChild(searchBox('Search path, enemy, item, skill…', state.q, (v) => { state.q = v; renderBrowse(); }));
	tools.appendChild(chips('', STATUS.map((st, i) => ({ key: st.key, label: st.label, dot: st.color, n: fmt(totals[i]) })),
		state.status, renderBrowse));
	const folders = new Map();
	for (const s of SPRITES) {
		const parts = s.dir.split('/');
		for (let d = 1; d <= Math.min(2, parts.length); d++) {
			const key = parts.slice(0, d).join('/');
			folders.set(key, (folders.get(key) || 0) + 1);
		}
	}
	tools.appendChild(select('Folder', [['', 'All folders'], ...[...folders.keys()].sort().map((f) =>
		[f, `${f.includes('/') ? '  ' : ''}${f} (${folders.get(f)})`])], state.folder,
	(v) => { state.folder = v; renderBrowse(); }));
	tools.appendChild(select('Used as', [['', 'Any use'], ...Object.keys(KIND_COUNTS).sort().map((k) =>
		[k, `${k} (${KIND_COUNTS[k]})`])], state.kind, (v) => { state.kind = v; renderBrowse(); }));
	tools.appendChild(select('Exclusion', [['', 'Any'], ...Object.keys(GROUPS).map((g) => [g, g])], state.group,
		(v) => { state.group = v; renderBrowse(); }));
	tools.appendChild(chips('View', [{ key: 'grid', label: 'Grid' }, { key: 'list', label: 'List' }],
		new Set([state.view]), () => {}));
	tools.lastChild.addEventListener('click', (ev) => {
		const button = ev.target.closest('.chip');
		if (!button) return;
		state.view = button.dataset.key;
		store('view', state.view);
		tools.lastChild.querySelectorAll('.chip').forEach((c) => c.classList.toggle('on', c.dataset.key === state.view));
		renderBrowse();
	});
	const counter = document.createElement('span');
	counter.className = 'count';
	counter.id = 'count';
	tools.appendChild(counter);
}

// --- the drawer ----------------------------------------------------------------------------------------------------

function openDrawer(i) {
	const s = SPRITES[i];
	if (!s) return;
	state.selected = i;
	document.querySelectorAll('.spr.sel, .lrow.sel').forEach((n) => n.classList.remove('sel'));
	document.querySelectorAll(`[data-i="${i}"]`).forEach((n) => n.classList.add('sel'));
	const st = statusOf(s);
	const drawer = document.getElementById('drawer');
	drawer.hidden = false;
	drawer.innerHTML = `<button class="btn close" id="dclose">Close</button>
		<div class="badge" style="color:${st.color}">${st.label}</div>
		<div class="big"><div class="sprite-frame">${img(s.path, 128).replace(' loading="lazy"', '')}</div></div>
		<div class="path">assets/dcss/${esc(s.path)}</div>
		${s.group ? `<p class="small"><b>Excluded: ${esc(s.group)}.</b> <span class="muted">${esc(GROUPS[s.group] || '')}</span></p>` : ''}
		<h4 style="margin-top:14px">${s.uses.length ? `Used by (${s.uses.length})` : 'Not used'}</h4>
		${s.uses.map((u) => `<div class="use">${useLine(u)}</div>`).join('')}`;
	document.getElementById('dclose').addEventListener('click', closeDrawer);
	if (location.hash.slice(1) !== s.path) history.replaceState(null, '', '#' + encodeURI(s.path));
}

function closeDrawer() {
	document.getElementById('drawer').hidden = true;
	state.selected = -1;
	document.querySelectorAll('.spr.sel, .lrow.sel').forEach((n) => n.classList.remove('sel'));
	history.replaceState(null, '', location.pathname);
}

document.getElementById('main').addEventListener('click', (ev) => {
	const node = ev.target.closest('[data-i]');
	if (node) openDrawer(Number(node.dataset.i));
	const goto = ev.target.closest('[data-folder]');
	if (goto) {
		state.folder = goto.dataset.folder;
		setTab('browse');
	}
	const group = ev.target.closest('[data-group]');
	if (group) {
		state.group = group.dataset.group;
		state.status.clear();
		setTab('browse');
	}
});
document.addEventListener('keydown', (ev) => { if (ev.key === 'Escape') closeDrawer(); });

// --- the folders and exclusions tabs -------------------------------------------------------------------------------

function renderFolders() {
	document.getElementById('tools').innerHTML = '<span class="muted small">Coverage per folder (two levels). Click a folder to browse it.</span>';
	const rows = new Map();
	for (const s of SPRITES) {
		const parts = s.dir.split('/');
		for (let d = 1; d <= Math.min(2, parts.length); d++) {
			const key = parts.slice(0, d).join('/');
			if (!rows.has(key)) rows.set(key, [0, 0, 0]);
			rows.get(key)[s.status] += 1;
		}
	}
	const html = [...rows.keys()].sort().map((key) => {
		const [u, n, x] = rows.get(key);
		const total = u + n + x;
		const top = !key.includes('/');
		const bar = `<div class="bar">${[u, n, x].map((v, i) => v ? `<span style="width:${100 * v / total}%;background:${STATUS[i].color}"></span>` : '').join('')}</div>`;
		return `<tr${top ? ' style="background:var(--surface-2)"' : ''}><td style="padding-left:${top ? 8 : 24}px">
			<a href="#" data-folder="${esc(key)}" class="${top ? 'name' : ''}" style="font-family:var(--mono);font-size:12.5px">${esc(key)}</a></td>
			<td class="num">${total}</td><td class="num">${u}</td><td class="num">${n}</td><td class="num">${x}</td>
			<td class="num">${total - x ? pct(u / (total - x), 1) : '—'}</td><td>${bar}</td></tr>`;
	}).join('');
	document.getElementById('main').innerHTML = `<table class="t"><tr><th>Folder</th><th>Total</th><th>Used</th>
		<th>Unused</th><th>Excluded</th><th>Used of usable</th><th></th></tr>${html}</table>`;
	document.querySelectorAll('[data-folder]').forEach((a) => a.addEventListener('click', (ev) => ev.preventDefault()));
}

function renderGroups() {
	document.getElementById('tools').innerHTML = '<span class="muted small">Why the excluded sprites are left out of the usable count. Click a group to browse it.</span>';
	const counts = {};
	for (const s of SPRITES) if (s.group) counts[s.group] = (counts[s.group] || 0) + 1;
	document.getElementById('main').innerHTML = `<table class="t"><tr><th>Group</th><th>Sprites</th><th>Reason</th></tr>
		${Object.keys(GROUPS).map((g) => `<tr><td><a href="#" data-group="${esc(g)}" class="name">${esc(g)}</a></td>
		<td class="num">${counts[g] || 0}</td><td>${esc(GROUPS[g])}</td></tr>`).join('')}</table>`;
	document.querySelectorAll('[data-group]').forEach((a) => a.addEventListener('click', (ev) => ev.preventDefault()));
}

const TABS = [['browse', 'Browse'], ['folders', 'By folder'], ['groups', 'Exclusion groups']];
const tabsBox = document.createElement('div');
tabsBox.className = 'tabs';
tabsBox.innerHTML = TABS.map(([k, label]) => `<button data-tab="${k}">${esc(label)}</button>`).join('');
document.getElementById('tabs-slot').appendChild(tabsBox);
tabsBox.addEventListener('click', (ev) => {
	const button = ev.target.closest('button');
	if (button) setTab(button.dataset.tab);
});

function setTab(tab) {
	state.tab = tab;
	tabsBox.querySelectorAll('button').forEach((bt) => bt.classList.toggle('on', bt.dataset.tab === tab));
	if (tab === 'browse') {
		browseTools();
		renderBrowse();
	} else if (tab === 'folders') {
		renderFolders();
	} else {
		renderGroups();
	}
}

function openTarget() {
	const target = hashTarget();
	const s = BY_PATH.get(target);
	if (!s) return;
	state.q = ''; state.status.clear(); state.kind = ''; state.group = '';
	state.folder = s.dir;
	setTab('browse');
	openDrawer(s.i);
	const node = document.querySelector(`[data-i="${s.i}"]`);
	if (node) node.scrollIntoView({ block: 'center' });
}

setTab('browse');
openTarget();
window.addEventListener('hashchange', openTarget);
