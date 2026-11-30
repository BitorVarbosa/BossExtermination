// The skills page: every SkillDef with its numbers, effects and users.
'use strict';

const SKILLS = DATA.skills;
const CATEGORIES = [
	['Spell', 'Spells the hero learns from tomes and casts with mana; a school and a circle.'],
	['Technique', 'Physical skills taught by manuals: a multiple of the caster\'s weapon strike.'],
	['Party skill', 'Skills of the class kits and the guild members without a school.'],
	['Basic attack', 'Bump attacks of weapons and of the bare-handed hero.'],
	['Weapon skill', 'Skills a worn item grants: a launcher\'s shot, a staff\'s spell.'],
	['Item use', 'What a potion, scroll, wand, food or thrown item casts when used.'],
	['Enemy attack', 'Enemies\' basic (bump) attacks.'],
	['Enemy skill', 'Enemies\' other skills: bolts, breaths, curses, buffs, summons.'],
	['Other', 'Skills that fit no group above.'],
];
const CAT_ORDER = CATEGORIES.map((c) => c[0]);
const CAT_COLORS = {
	'Spell': '#7a5cc4', 'Technique': '#b5651d', 'Party skill': '#2f7d6d', 'Basic attack': '#6b6b6b',
	'Weapon skill': '#8a6d1f', 'Item use': '#2f6fb0', 'Enemy attack': '#a33a3a', 'Enemy skill': '#c0392b',
	'Other': '#7d7a73',
};
const USER_KINDS = [
	['class', 'Class kits'], ['member', 'Guild members'], ['item', 'Items'], ['enemy', 'Enemies'], ['pet', 'Pets'],
	['boss', 'Bosses'], ['behaviour', 'AI behaviours'], ['other', 'Other'],
];

const state = { q: '', cats: new Set(), school: '', element: '', type: new Set(), circles: new Set(), tags: new Set(),
	sort: 'category' };

for (const s of SKILLS) {
	s._type = s.elements.length ? (s.physical ? 'physical' : 'magical') : 'none';
	s._users = {};
	for (const u of s.users) (s._users[u[0]] = s._users[u[0]] || []).push(u);
	s._text = [s.name, s.id, s.category, s.school, s.description, ...s.effects, ...s.elements.map((e) => e.name),
		...s.users.map((u) => u[1].replace('|', ' '))].join(' ').toLowerCase();
}

const count = (pred) => SKILLS.filter(pred).length;
const tiles = [
	{ v: SKILLS.length, k: 'skills' },
	...CATEGORIES.filter(([c]) => count((s) => s.category === c)).map(([c]) => ({ v: count((s) => s.category === c),
		k: c, dot: CAT_COLORS[c] })),
];

document.getElementById('app').innerHTML = header('skills.html', 'Skill Compendium',
	'Every spell, technique, attack, item use and enemy skill', tiles)
	+ `<div class="toolbar"><div class="wrap" id="tools"></div></div>
	<main><div class="wrap" id="main"></div></main>`
	+ footer('Damage is each skill\'s base number, before the caster\'s stats, level or rank.');
wireTheme();

const style = document.createElement('style');
style.textContent = `
	.srow { grid-template-columns: 36px minmax(170px, 1.5fr) 150px minmax(110px, 1fr) 54px 46px minmax(120px, 1fr) 110px 70px; }
	.sdetail { grid-template-columns: minmax(260px, 1.3fr) minmax(220px, 1fr) minmax(220px, 1fr); }
	@media (max-width: 1100px) {
		.srow { grid-template-columns: 36px minmax(150px, 1fr) 140px 54px 46px 100px; }
		.srow .c-el, .srow .c-reach, .srow .c-users { display: none; }
		.sdetail { grid-template-columns: 1fr 1fr; }
	}
	@media (max-width: 640px) {
		.srow { grid-template-columns: 36px 1fr auto; }
		.srow .c-mana, .srow .c-cd, .srow .c-dmg { display: none; }
		.sdetail { grid-template-columns: 1fr; }
	}
	.catdot { width: 10px; height: 10px; border-radius: 3px; display: inline-block; }
	.sprites-row { display: flex; gap: 10px; flex-wrap: wrap; align-items: flex-end; }
	.sprites-row .small { text-align: center; }
`;
document.head.appendChild(style);

function damageText(s) {
	if (s.technique) return `strike ×${fmt(s.factor, 2)}`;
	if (!s.damage && !s.elements.length) return '';
	const pctLine = s.effects.find((line) => /of its health/i.test(line));
	if (!s.damage && pctLine) return 'share of health';
	return `${fmt(s.damage, 1)}${s.hits > 1 ? ` ×${s.hits}` : ''}`;
}

function elementsHtml(s) {
	if (!s.elements.length) return '<span class="muted small">no damage</span>';
	return s.elements.map((e) => `<span class="el small" style="--c:${e.color}">${esc(e.name)}</span>`).join(' ')
		+ ` <span class="badge soft">${s.physical ? 'physical' : 'magical'}</span>`;
}

function rowHtml(s) {
	const school = [s.school, s.circle ? `C${s.circle}` : '', s.power].filter(Boolean).join(' · ');
	return `<details class="row" id="${esc(s.id)}"><summary class="srow">
		<span>${img(s.icon, 32, s.name)}</span>
		<span><div class="name">${esc(s.name)}${s.boss_kit ? ' <span class="badge rank-boss">boss kit</span>' : ''}</div>
			<div class="id">${esc(s.id)}</div></span>
		<span><span class="badge" style="color:${CAT_COLORS[s.category]}">${esc(s.category)}</span>
			${school ? `<div class="small muted">${esc(school)}</div>` : ''}</span>
		<span class="c-el">${elementsHtml(s)}</span>
		<span class="c-mana"><div class="cell-k">MP</div><div class="num">${s.mana || '—'}</div></span>
		<span class="c-cd"><div class="cell-k">CD</div><div class="num">${s.cooldown || '—'}</div></span>
		<span class="c-reach small">${esc(s.range)}${s.area ? `<div class="muted">${esc(s.area)}</div>` : ''}</span>
		<span class="c-dmg"><div class="cell-k">Damage</div><div class="num">${esc(damageText(s)) || '—'}</div></span>
		<span class="c-users"><div class="cell-k">Users</div><div class="num">${s.users.length}</div></span>
	</summary><div class="detail sdetail">${detailHtml(s)}</div></details>`;
}

function usersHtml(s) {
	if (!s.users.length) return '<div class="muted">No content references it.</div>';
	return USER_KINDS.filter(([k]) => s._users[k]).map(([k, label]) => {
		const list = s._users[k];
		let body;
		if (k === 'enemy') {
			body = list.map((u) => `<a href="enemies.html#${esc(u[2])}">${esc(u[1])}</a>`).join(', ');
		} else if (k === 'item') {
			const how = {};
			for (const u of list) {
				const [verb, name] = u[1].split('|');
				(how[verb] = how[verb] || []).push(name);
			}
			body = Object.entries(how).map(([verb, names]) =>
				`<div><span class="muted">${esc(verb)}:</span> ${names.map(esc).join(', ')}</div>`).join('');
		} else {
			body = list.map((u) => esc(u[1])).join('<br>');
		}
		return `<div style="margin-bottom:8px"><div class="cell-k">${esc(label)} (${list.length})</div><div class="small">${body}</div></div>`;
	}).join('');
}

function detailHtml(s) {
	const numbers = `<div class="kv">
		<span>Category</span><span>${esc(s.category)}</span>
		${s.school ? `<span>School</span><span>${esc(s.school)}</span>` : ''}
		${s.circle ? `<span>Circle</span><span>${s.circle}${s.requirement ? ` · ${esc(s.requirement)}` : ''}</span>` : ''}
		${!s.circle && s.requirement ? `<span>Requires</span><span>${esc(s.requirement)}</span>` : ''}
		${s.power ? `<span>Power band</span><span>${esc(s.power)}</span>` : ''}
		${s.technique ? `<span>Weapon strike ×</span><span>${fmt(s.factor, 2)}</span>` : ''}
		<span>Mana</span><span>${s.mana || 'none'}</span>
		<span>Cooldown</span><span>${s.cooldown ? s.cooldown + ' turns' : 'none'}</span>
		<span>Targeting</span><span>${esc(s.targeting)} · ${esc(s.aim)}${s.los ? ' · needs line of sight' : ''}</span>
		<span>Reach</span><span>${esc(s.range)}${s.area ? ' · ' + esc(s.area) : ''}</span>
		${s.predicate ? `<span>Targets</span><span>${esc(s.predicate)}</span>` : ''}
		<span>Scales with</span><span>${esc(s.scaling)}</span>
		<span>Crit</span><span>${s.crit ? `${pct(s.crit, 1)} · ×${fmt(s.crit_mult, 2)}` : '—'}</span>
		<span>Damage type</span><span>${elementsHtml(s)}</span>
		<span>Cast colour</span><span><span class="el" style="--c:${s.color}">${esc(s.color)}</span></span>
	</div>`;
	const effects = `<div><h4>Effects</h4>${s.effects.length ? `<ul class="plain">${s.effects.map((e) =>
		`<li>${esc(e)}</li>`).join('')}</ul>` : '<div class="muted">No effect line.</div>'}
		${s.description ? `<h4 style="margin-top:12px">Description</h4><div class="flavour">${esc(s.description)}</div>` : ''}
		<h4 style="margin-top:12px">Sprites</h4><div class="sprites-row">
		${[['icon', s.icon], ['projectile', s.projectile], ['impact', s.impact]].filter(([, p]) => p).map(([k, p]) =>
		`<a class="sprite-frame" href="sprites.html#${esc(p)}">${img(p, 48)}<div class="small muted">${k}</div></a>`).join('')}
		</div></div>`;
	return effects + `<div><h4>Numbers</h4>${numbers}</div>` + `<div><h4>Used by</h4>${usersHtml(s)}</div>`;
}

const rowCache = new Map();
function cachedRow(s) {
	if (!rowCache.has(s.id)) rowCache.set(s.id, rowHtml(s));
	return rowCache.get(s.id);
}

function filtered() {
	const q = state.q;
	const list = SKILLS.filter((s) => (!state.cats.size || state.cats.has(s.category))
		&& (!state.school || s.school === state.school)
		&& (!state.element || s.elements.some((e) => e.name === state.element))
		&& (!state.type.size || state.type.has(s._type))
		&& (!state.circles.size || state.circles.has(String(s.circle)))
		&& (!state.tags.has('boss') || s.boss_kit)
		&& (!state.tags.has('unused') || !s.users.length)
		&& (!q || s._text.includes(q)));
	const by = {
		category: (a, b) => CAT_ORDER.indexOf(a.category) - CAT_ORDER.indexOf(b.category)
			|| (a.school || '').localeCompare(b.school || '') || a.circle - b.circle || a.name.localeCompare(b.name),
		name: (a, b) => a.name.localeCompare(b.name),
		mana: (a, b) => b.mana - a.mana || a.name.localeCompare(b.name),
		damage: (a, b) => b.damage * b.hits - a.damage * a.hits || a.name.localeCompare(b.name),
		cooldown: (a, b) => b.cooldown - a.cooldown || a.name.localeCompare(b.name),
		users: (a, b) => b.users.length - a.users.length || a.name.localeCompare(b.name),
	}[state.sort];
	return list.sort(by);
}

function render() {
	const list = filtered();
	document.getElementById('count').textContent = `${list.length} of ${SKILLS.length}`;
	const main = document.getElementById('main');
	if (!list.length) {
		main.innerHTML = '<div class="empty">No skill matches these filters.</div>';
		return;
	}
	if (state.sort !== 'category') {
		main.innerHTML = `<div class="list">${list.map(cachedRow).join('')}</div>`;
		return;
	}
	main.innerHTML = CATEGORIES.map(([cat, note]) => {
		const rows = list.filter((s) => s.category === cat);
		if (!rows.length) return '';
		return `<div class="section-h"><h2><span class="catdot" style="background:${CAT_COLORS[cat]}"></span> ${esc(cat)}</h2>
			<span class="muted">${rows.length} · ${esc(note)}</span></div><div class="list">${rows.map(cachedRow).join('')}</div>`;
	}).join('');
}

function buildTools() {
const tools = document.getElementById('tools');
tools.innerHTML = '';
tools.appendChild(searchBox('Search name, effect, user…', state.q, (v) => { state.q = v; render(); }));
tools.appendChild(chips('', CATEGORIES.filter(([c]) => count((s) => s.category === c)).map(([c]) => ({ key: c, label: c,
	dot: CAT_COLORS[c], n: count((s) => s.category === c) })), state.cats, render));
tools.appendChild(chips('Damage', [['physical', 'Physical'], ['magical', 'Magical'], ['none', 'No damage']].map(([k, l]) =>
	({ key: k, label: l, n: count((s) => s._type === k) })), state.type, render));
const schools = [...new Set(SKILLS.map((s) => s.school).filter(Boolean))].sort();
tools.appendChild(select('School', [['', 'All schools'], ...schools.map((x) => [x, `${x} (${count((s) => s.school === x)})`])],
	state.school, (v) => { state.school = v; render(); }));
const elements = [...new Set(SKILLS.flatMap((s) => s.elements.map((e) => e.name)))].sort();
tools.appendChild(select('Element', [['', 'All elements'], ...elements.map((x) =>
	[x, `${x} (${count((s) => s.elements.some((e) => e.name === x))})`])], state.element,
(v) => { state.element = v; render(); }));
tools.appendChild(chips('Circle', [1, 2, 3, 4].map((c) => ({ key: String(c), label: 'C' + c,
	n: count((s) => s.circle === c) })), state.circles, render));
tools.appendChild(chips('', [{ key: 'boss', label: 'Boss kit', n: count((s) => s.boss_kit) },
	{ key: 'unused', label: 'No users', n: count((s) => !s.users.length) }], state.tags, render));
tools.appendChild(select('Sort', [['category', 'Category'], ['name', 'Name'], ['damage', 'Damage (high first)'],
	['mana', 'Mana (high first)'], ['cooldown', 'Cooldown (long first)'], ['users', 'Users (most first)']], state.sort,
(v) => { state.sort = v; render(); }));
const counter = document.createElement('span');
counter.className = 'count';
counter.id = 'count';
tools.appendChild(counter);
}

function openTarget() {
	const target = hashTarget();
	if (!target || reveal(target)) return;
	state.q = ''; state.cats.clear(); state.type.clear(); state.circles.clear(); state.tags.clear();
	state.school = ''; state.element = '';
	buildTools();
	render();
	reveal(target);
}

buildTools();
render();
openTarget();
window.addEventListener('hashchange', openTarget);
