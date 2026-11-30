// The enemies page: every enemy kind, the named champion forms, the champion powers and the boss and rank rules.
'use strict';

const ENEMIES = DATA.enemies;
const RULES = DATA.rules || {};
const RANKS = ['minion', 'standard', 'strong', 'elite'];
const RANK_NAMES = { minion: 'Minion', standard: 'Standard', strong: 'Strong', elite: 'Elite', boss: 'Boss' };
const TAGS = [
	['boss', 'Boss-eligible'],
	['guardian', 'Shrine guardian'],
	['colosseum', 'Colosseum'],
	['pet', 'Tameable'],
	['summon', 'Summoned'],
	['nospawn', 'Never spawns on its own'],
	['tall', 'Tall sprite'],
	['still', 'Immobile'],
];

const state = {
	tab: 'kinds', q: '', ranks: new Set(), tiers: new Set(), tags: new Set(), family: '', biome: '', sort: 'level',
	namedQ: '', namedFamily: '',
};

// --- derived fields ------------------------------------------------------------------------------------------------

for (const e of ENEMIES) {
	e._tags = new Set();
	e._biomes = [];
	for (const a of e.appears) {
		if (a[0] === 'biome') e._biomes.push(...a[1]);
		else e._tags.add(a[0]);
	}
	if (!e._biomes.length && !e._tags.has('colosseum') && !e._tags.has('boss') && !e._tags.has('guardian')) {
		e._tags.add('nospawn');
	}
	if (e.tall && e.tall.length) e._tags.add('tall');
	if (!e.moves) e._tags.add('still');
	e._text = [e.name, e.id, e.family_name, e.role, e.behaviour, e.description, e.lore, e.rank_name,
		...e.attacks.map((a) => a.name + ' ' + (a.element || '') + ' ' + a.effects.join(' ')), ...e.passives,
		...e.appears.map((a) => Array.isArray(a[1]) ? a[1].join(' ') : a[1])].join(' ').toLowerCase();
}

const FAMILY_NAMES = DATA.families || {};
const familyCounts = {};
for (const e of ENEMIES) familyCounts[e.family] = (familyCounts[e.family] || 0) + 1;
const biomeCounts = {};
for (const e of ENEMIES) for (const b of new Set(e._biomes)) biomeCounts[b] = (biomeCounts[b] || 0) + 1;

// --- page ----------------------------------------------------------------------------------------------------------

const count = (pred) => ENEMIES.filter(pred).length;
const tiles = [
	{ v: ENEMIES.length, k: 'enemy kinds' },
	...RANKS.map((r) => ({ v: count((e) => e.rank === r), k: RANK_NAMES[r], dot: rankColor(r) })),
	{ v: count((e) => e._tags.has('boss')), k: 'boss-eligible', dot: rankColor('boss') },
	{ v: DATA.named.length, k: 'named champions' },
	{ v: Object.keys(familyCounts).length, k: 'families' },
];

document.getElementById('app').innerHTML = header('enemies.html', 'Enemy Bestiary',
	'Every enemy kind: rank, tier, levels, stats, attacks and where it appears', tiles)
	+ `<div class="toolbar"><div class="wrap" id="tools"></div></div>
	<main><div class="wrap" id="main"></div></main>`
	+ footer('Numbers at the two ends of each kind\'s level range, as the bestiary reads them (an on-level party for XP).');
wireTheme();

const TABS = [
	['kinds', `Kinds (${ENEMIES.length})`],
	['named', `Named champions (${DATA.named.length})`],
	['rules', 'Powers and rules'],
];
const tabsBox = document.createElement('div');
tabsBox.className = 'tabs';
tabsBox.innerHTML = TABS.map(([k, label]) => `<button data-tab="${k}">${esc(label)}</button>`).join('');
document.getElementById('tabs-slot').appendChild(tabsBox);
tabsBox.addEventListener('click', (ev) => {
	const button = ev.target.closest('button');
	if (button) setTab(button.dataset.tab);
});

const style = document.createElement('style');
style.textContent = `
	.erow { grid-template-columns: 44px minmax(170px, 1.6fr) 118px 74px 104px 92px minmax(170px, 2fr) 92px; }
	.edetail { grid-template-columns: max-content minmax(260px, 1.4fr) minmax(240px, 1fr); }
	@media (max-width: 1100px) {
		.erow { grid-template-columns: 44px minmax(150px, 1fr) 110px 74px 100px; }
		.erow .c-atk, .erow .c-def, .erow .c-xp { display: none; }
		.edetail { grid-template-columns: max-content 1fr; }
		.edetail > :last-child { grid-column: 1 / -1; }
	}
	@media (max-width: 640px) {
		.erow { grid-template-columns: 40px 1fr auto; }
		.erow .c-lv, .erow .c-hp { display: none; }
		.edetail { grid-template-columns: 1fr; }
	}
	.atk-names { font-size: 12.5px; color: var(--muted); }
	.atk-names b { color: var(--text); font-weight: 500; }
	.share { color: var(--faint); font-size: 11.5px; }
`;
document.head.appendChild(style);

// --- the kinds tab -------------------------------------------------------------------------------------------------

function attackLine(a) {
	if (a.percent) return `${pct(a.percent)} of health`;
	if (!a.damage) return '';
	return `${span(a.damage[0], a.damage[1])}${a.hits > 1 ? ` ×${a.hits}` : ''}`;
}

function rowHtml(e) {
	const rank = `<span class="badge rank-${e.rank}">${esc(e.rank_name)}</span>`;
	const atk = e.attacks.slice(0, 3).map((a) =>
		`<b>${esc(a.name)}</b> ${esc(attackLine(a))}`).join(' · ') + (e.attacks.length > 3
		? ` · +${e.attacks.length - 3}` : '');
	const defence = [e.armour ? `Arm ${fmt(e.armour)}` : '', e.evasion ? `Eva ${pct(e.evasion)}` : '']
		.filter(Boolean).join(' · ') || '<span class="muted">—</span>';
	return `<details class="row" id="${esc(e.id)}"><summary class="erow">
		<span>${img(e.sprite, 40, e.name)}</span>
		<span><div class="name">${esc(e.name)}${e.tall.length ? ' <span class="badge soft">tall</span>' : ''}</div>
			<div class="small muted">${esc(e.family_name || '—')}${e.role ? ' · ' + esc(e.role) : ''}</div></span>
		<span>${rank} <span class="badge soft">T${e.tier}</span></span>
		<span class="c-lv"><div class="cell-k">Level</div><div class="num">${e.level_max
			? span(e.level_min, e.level_max) : '—'}</div></span>
		<span class="c-hp"><div class="cell-k">Health</div><div class="num">${span(e.hp[0], e.hp[1])}</div></span>
		<span class="c-def small">${defence}</span>
		<span class="c-atk atk-names">${atk}</span>
		<span class="c-xp"><div class="cell-k">XP</div><div class="num small">${span(e.xp[0], e.xp[1])}</div></span>
	</summary><div class="detail edetail">${detailHtml(e)}</div></details>`;
}

function detailHtml(e) {
	const look = `<div style="display:flex;flex-direction:column;gap:8px;align-items:center">
		<a class="sprite-frame" href="sprites.html#${esc(e.sprite)}" title="Show in the sprite page">${img(e.sprite, 96, e.name)}</a>
		${e.tall.length ? `<div class="sprite-frame">${tallImg(e.tall, 48)}<div class="small muted">map (tall)</div></div>` : ''}
		<div class="id">${esc(e.id)}</div>
		<div class="small muted">${e.origin === 'table' ? 'row of enemies.tsv' : 'hand-made file'}</div>
	</div>`;

	const attacks = `<div><h4>Attacks and skills</h4><table class="t"><tr><th></th><th>Skill</th><th>Reach</th>
		<th>Damage (Lv ${e.level_max ? span(e.level_min, e.level_max) : '—'})</th><th>CD</th></tr>
		${e.attacks.map((a) => `<tr><td>${img(a.icon, 24)}</td>
			<td><a href="skills.html#${esc(a.id)}">${esc(a.name)}</a>${a.basic ? ' <span class="badge soft">basic</span>' : ''}
				${a.effects.length ? `<div class="small muted">${a.effects.map(esc).join('<br>')}</div>` : ''}</td>
			<td class="small">${esc(a.range)}${a.area ? `<div class="muted">${esc(a.area)}</div>` : ''}</td>
			<td class="num">${a.element ? `${esc(attackLine(a))} <span class="el" style="--c:${a.element_color}">${esc(a.element)}</span>` : '<span class="muted">—</span>'}</td>
			<td class="num">${a.cooldown || '—'}</td></tr>`).join('')}
		</table>
		${e.behaviour ? `<h4 style="margin-top:12px">Behaviour</h4><div>${esc(e.behaviour)}</div>` : ''}
		${e.passives.length ? `<h4 style="margin-top:12px">Passives</h4><ul class="plain">${e.passives.map((p) =>
			`<li>${esc(p)}</li>`).join('')}</ul>` : ''}
		${e.description || e.lore ? `<h4 style="margin-top:12px">Description</h4><div>${esc(e.description)}</div>
			${e.lore ? `<div class="flavour">${esc(e.lore)}</div>` : ''}` : ''}
	</div>`;

	const flags = [
		e.moves ? '' : 'never moves', e.pushable ? '' : 'not pushable', e.blocks_sight ? 'blocks sight' : '',
		e.corpse ? 'leaves a corpse' : 'leaves no corpse',
	].filter(Boolean).join(' · ');
	const resists = e.resists.length ? e.resists.map((r) => {
		const amount = r.value >= 1 ? 'immune' : (r.value > 0 ? pct(r.value) : `weak ${pct(-r.value)}`);
		return `<span class="el" style="--c:${r.color}">${esc(r.name)} ${amount}</span>`;
	}).join(' &nbsp;') : '<span class="muted">none</span>';
	const where = e.appears.map((a) => {
		if (a[0] === 'biome') {
			return `<li>Spawns in ${esc(a[1].join(', '))} <span class="share">${pct(a[2], 1)} of the table's weight</span></li>`;
		}
		return `<li>${esc(a[1])}</li>`;
	}).join('');
	const stats = `<div><h4>Stats</h4><div class="kv">
		<span>Rank · tier</span><span>${esc(e.rank_name)} · tier ${e.tier}</span>
		<span>Level range</span><span>${e.level_max ? span(e.level_min, e.level_max) : '—'}</span>
		<span>Max Health</span><span class="num">${span(e.hp[0], e.hp[1])} <span class="muted">(block ${fmt(e.hp_base)})</span></span>
		<span>Damage factor</span><span class="num">×${span(e.dmg_factor[0], e.dmg_factor[1], 2)}</span>
		<span>Armour</span><span class="num">${fmt(e.armour)}</span>
		<span>Evasion</span><span class="num">${pct(e.evasion)}</span>
		${e.stats.map((s) => `<span>${esc(s.name)}</span><span class="num">${fmt(s.value, 2)}</span>`).join('')}
		<span>Resists</span><span>${resists}</span>
		<span>XP</span><span class="num">${span(e.xp[0], e.xp[1])}</span>
		<span>Gold</span><span class="num">${e.gold[1] ? span(e.gold[0], e.gold[1]) : '—'}</span>
		<span>Initiative</span><span class="num">${e.initiative}</span>
		<span>Perception</span><span class="num">${e.aggro} cells</span>
		<span>Traits</span><span>${esc(flags)}</span>
	</div>
	<h4 style="margin-top:12px">Where it appears</h4>
	${where ? `<ul class="plain">${where}</ul>` : '<div class="muted">Nowhere on its own.</div>'}</div>`;
	return look + attacks + stats;
}

const rowCache = new Map();
function cachedRow(e) {
	if (!rowCache.has(e.id)) rowCache.set(e.id, rowHtml(e));
	return rowCache.get(e.id);
}

function filtered() {
	const q = state.q;
	const list = ENEMIES.filter((e) => (!state.ranks.size || state.ranks.has(e.rank))
		&& (!state.tiers.size || state.tiers.has(String(e.tier)))
		&& (!state.family || e.family === state.family)
		&& (!state.biome || e._biomes.includes(state.biome))
		&& [...state.tags].every((t) => e._tags.has(t))
		&& (!q || e._text.includes(q)));
	const by = {
		level: (a, b) => a.level_min - b.level_min || a.name.localeCompare(b.name),
		name: (a, b) => a.name.localeCompare(b.name),
		tier: (a, b) => a.tier - b.tier || a.level_min - b.level_min,
		hp: (a, b) => b.hp[1] - a.hp[1],
		xp: (a, b) => b.xp[1] - a.xp[1],
		family: (a, b) => (a.family_name || '').localeCompare(b.family_name || '') || a.level_min - b.level_min,
		rank: (a, b) => RANKS.indexOf(b.rank) - RANKS.indexOf(a.rank) || a.level_min - b.level_min,
	}[state.sort];
	return list.sort(by);
}

function renderKinds() {
	const list = filtered();
	document.getElementById('kcount').textContent = `${list.length} of ${ENEMIES.length}`;
	const main = document.getElementById('main');
	main.innerHTML = list.length
		? `<div class="list">${list.map(cachedRow).join('')}</div>`
		: '<div class="empty">No enemy matches these filters.</div>';
}

function kindsTools() {
	const tools = document.getElementById('tools');
	tools.innerHTML = '';
	tools.appendChild(searchBox('Search name, skill, family, biome…', state.q, (v) => { state.q = v; renderKinds(); }));
	tools.appendChild(chips('Rank', RANKS.map((r) => ({ key: r, label: RANK_NAMES[r], dot: rankColor(r),
		n: count((e) => e.rank === r) })), state.ranks, renderKinds));
	tools.appendChild(chips('Tier', [1, 2, 3, 4, 5, 6].map((t) => ({ key: String(t), label: 'T' + t,
		n: count((e) => e.tier === t) })), state.tiers, renderKinds));
	const families = Object.keys(familyCounts).sort((a, b) =>
		(FAMILY_NAMES[a] || a).localeCompare(FAMILY_NAMES[b] || b));
	tools.appendChild(select('Family', [['', 'All families'], ...families.map((f) =>
		[f, `${FAMILY_NAMES[f] || f || '(none)'} (${familyCounts[f]})`])], state.family,
	(v) => { state.family = v; renderKinds(); }));
	const biomes = Object.keys(biomeCounts).sort();
	tools.appendChild(select('Biome', [['', 'All biomes'], ...biomes.map((b) => [b, `${b} (${biomeCounts[b]})`])],
		state.biome, (v) => { state.biome = v; renderKinds(); }));
	tools.appendChild(chips('', TAGS.filter(([k]) => count((e) => e._tags.has(k))).map(([k, label]) =>
		({ key: k, label, n: count((e) => e._tags.has(k)) })), state.tags, renderKinds));
	tools.appendChild(select('Sort', [['level', 'Level'], ['name', 'Name'], ['tier', 'Tier'], ['rank', 'Rank'],
		['family', 'Family'], ['hp', 'Health (high first)'], ['xp', 'XP (high first)']], state.sort,
	(v) => { state.sort = v; renderKinds(); }));
	const expand = document.createElement('button');
	expand.className = 'btn';
	expand.textContent = 'Expand all';
	expand.addEventListener('click', () => {
		const rows = document.querySelectorAll('#main details.row');
		const open = expand.textContent === 'Expand all';
		rows.forEach((r) => { r.open = open; });
		expand.textContent = open ? 'Collapse all' : 'Expand all';
	});
	tools.appendChild(expand);
	const counter = document.createElement('span');
	counter.className = 'count';
	counter.id = 'kcount';
	tools.appendChild(counter);
}

// --- the named champions tab ---------------------------------------------------------------------------------------

function renderNamed() {
	const q = state.namedQ;
	const list = DATA.named.filter((n) => (!state.namedFamily || n.family === state.namedFamily)
		&& (!q || `${n.name} ${n.id} ${n.family_name} ${n.lore}`.toLowerCase().includes(q)))
		.sort((a, b) => a.name.localeCompare(b.name));
	document.getElementById('ncount').textContent = `${list.length} of ${DATA.named.length}`;
	document.getElementById('main').innerHTML = `<p class="note">A champion (a floor's champion room, ${
		RULES.champion ? pct(RULES.champion.chance) + ' of floors' : ''}) may wear one of its family's named forms: the
		name, drawing and lore change; its kind, stats, powers and hoard stay the champion's.</p>
		<div class="cards">${list.map((n) => `<div class="card" id="${esc(n.id)}">
			<div class="sprite-frame">${img(n.sprite, 64, n.name)}</div>
			${n.tall.length ? `<div class="sprite-frame">${tallImg(n.tall, 32)}</div>` : ''}
			<div><div class="name">${esc(n.name)}</div><div class="small muted">${esc(n.family_name)}</div>
			<div class="small flavour" style="margin-top:4px">${esc(n.lore)}</div><div class="id">${esc(n.id)}</div></div>
		</div>`).join('')}</div>`;
}

function namedTools() {
	const tools = document.getElementById('tools');
	tools.innerHTML = '';
	tools.appendChild(searchBox('Search name or lore…', state.namedQ, (v) => { state.namedQ = v; renderNamed(); }));
	const fams = {};
	for (const n of DATA.named) fams[n.family] = (fams[n.family] || 0) + 1;
	tools.appendChild(select('Family', [['', 'All families'], ...Object.keys(fams).sort().map((f) =>
		[f, `${FAMILY_NAMES[f] || f} (${fams[f]})`])], state.namedFamily, (v) => { state.namedFamily = v; renderNamed(); }));
	const counter = document.createElement('span');
	counter.className = 'count';
	counter.id = 'ncount';
	tools.appendChild(counter);
}

// --- the rules tab -------------------------------------------------------------------------------------------------

function renderRules() {
	document.getElementById('tools').innerHTML = '<span class="muted small">The numbers every kind\'s rank, a champion and a boss add on top of the kind.</span>';
	const ranks = ['Minion', 'Standard', 'Strong', 'Elite', 'Boss'];
	const rankTable = RULES.rank_health ? `<table class="t" style="max-width:640px"><tr><th>Rank</th><th>Max Health ×</th>
		<th>Damage ×</th><th>XP and gold ×</th><th>Kinds</th></tr>${ranks.map((r, i) => `<tr>
		<td><span class="badge rank-${r.toLowerCase()}">${r}</span></td><td class="num">${fmt(RULES.rank_health[i], 2)}</td>
		<td class="num">${fmt(RULES.rank_damage[i], 2)}</td><td class="num">${fmt(RULES.rank_reward[i], 2)}</td>
		<td class="num">${i < 4 ? count((e) => e.rank === r.toLowerCase()) : count((e) => e._tags.has('boss')) + ' eligible'}</td></tr>`).join('')}</table>` : '';
	const b = RULES.boss;
	const boss = b ? `<div class="kv">
		<span>Floor 9's boss level</span><span>${b.level}</span>
		<span>Powers drawn</span><span>${b.powers} (worn only by a hero above level ${b.powers_above_level}; in the Abyss from floor ${b.abyss_powers_from})</span>
		<span>Guards</span><span>${span(b.guards[0], b.guards[1])} at levels ${span(b.guard_levels[0], b.guard_levels[1])}</span>
		<span>Kit skills by level</span><span>${b.skill_counts.map(([lv, n]) => `${n} from Lv ${lv}`).join(' · ')}</span>
		<span>Kit (draw order)</span><span>${b.kit.map(esc).join(' · ')}</span>
		<span>Boss bouts</span><span>${pct(b.bout_chance)} of days, levels ${span(b.bout_levels[0], b.bout_levels[1])}</span>
		<span>Kinds a boss may be</span><span>${b.kinds.map(esc).join(', ')}</span></div>` : '';
	const c = RULES.champion;
	const champ = c ? `<div class="kv">
		<span>Chance of a champion room</span><span>${pct(c.chance)}</span>
		<span>Health · damage · XP</span><span>${c.hp_percent}% · ${c.damage_percent}% · ${c.xp_percent}%</span>
		<span>Powers by floor</span><span>${c.powers_by_floor.map((n, i) => `F${i + 1}: ${n}`).join(' · ')}</span>
		<span>Level above the floor band</span><span>+${RULES.champion_offset}</span></div>` : '';
	const guardians = RULES.guardians ? RULES.guardians.map((g, i) => i < RULES.guardian_tops.length
		? `${esc(g)} (band top ≤ ${RULES.guardian_tops[i]})` : `${esc(g)} (above)`).join(' · ') : '';
	document.getElementById('main').innerHTML = `
		<div class="section-h"><h2>Ranks</h2></div>${rankTable}
		<div class="section-h"><h2>Champion powers</h2><span class="muted">${DATA.powers.length} powers, drawn by weight</span></div>
		<table class="t"><tr><th></th><th>Power</th><th>Effect (floor 1 to ${DATA.powers.length ? DATA.powers[0].cap + 1 : ''}+)</th><th>Weight</th></tr>${DATA.powers.map((p) => `<tr>
			<td>${img(p.icon, 24)}</td><td class="name">${esc(p.name)}</td>
			<td>${esc((p.line || p.description).replace('%d', span(p.amounts[0], p.amounts[1])))}</td>
			<td class="num">${fmt(p.weight, 2)}</td></tr>`).join('')}</table>
		<div class="section-h"><h2>Champions</h2></div>${champ}
		<div class="section-h"><h2>Bosses</h2></div>${boss}
		<div class="section-h"><h2>Shrine guardians</h2></div><div>${guardians}</div>`;
}

// --- tabs and the '#' target ---------------------------------------------------------------------------------------

function setTab(tab) {
	state.tab = tab;
	tabsBox.querySelectorAll('button').forEach((bt) => bt.classList.toggle('on', bt.dataset.tab === tab));
	if (tab === 'kinds') {
		kindsTools();
		renderKinds();
	} else if (tab === 'named') {
		namedTools();
		renderNamed();
	} else {
		renderRules();
	}
}

function openTarget() {
	const target = hashTarget();
	if (!target) return;
	if (target.startsWith('named.')) {
		setTab('named');
	} else if (state.tab !== 'kinds') {
		setTab('kinds');
	}
	if (!reveal(target) && target.startsWith('enemy.')) {
		state.q = '';
		state.ranks.clear(); state.tiers.clear(); state.tags.clear(); state.family = ''; state.biome = '';
		setTab('kinds');
		reveal(target);
	}
}

setTab('kinds');
openTarget();
window.addEventListener('hashchange', openTarget);
