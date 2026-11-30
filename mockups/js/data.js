/* =====================================================================================================================
   Boss Extermination mockups: data (the GDD's numbers, one place).
   BE.data.bosses (§12.1, §12.7-12.10, §2 S3 card copy, §15.2 tracker), BE.data.characters (§5, §2 S4), BE.data.items
   (§9.7, §9.9, §9.10 kit items and consumables), BE.data.scenarios A, B, C (§15.9, §15.2-15.4), BE.data.settings
   (§15.8 defaults), BE.data.random (§2 S3), BE.data.xpToNext (§6.4).
   Values marked "illustrative" are not fixed by the GDD (the checklist's scenarios say "illustrative values"); every
   other number is the spec's. SHARED FILE: screen agents read it, never edit it (ask for additions in your result).
   ===================================================================================================================== */
(function () {
  'use strict';
  var BE = window.BE;
  var D = BE.data = {};

  /* ------------------------------------------------------------------ bosses */
  D.bossOrder = ['morvath', 'glacius', 'pyraxis', 'gleaming'];
  D.bosses = {
    morvath: {
      id: 'morvath', def: 'boss.morvath', name: 'Morvath, the Lich King', shortName: 'Morvath', title: 'the Lich King',
      art: 'morvath', docSprite: 'boss_3', color: '#3BA7B5', accent: '#3BA7B5', hunt: 'hunt-morvath', colorName: 'necrotic teal-blue',
      style: 'SWARM', biome: 'The Necropolis', level: 15, levelExpert: 20, maxHp: 967, maxHpExpert: 1264,
      gate: 'NONE', structures: '3 Cursed Graveyards (optional)', structureName: 'Cursed Graveyard', escalation: 'Undead Rising waves',
      defense: 'Poison and Shadow immune', disposition: 'Hostile (dormant until seen)',
      lore: 'A king who would not stay buried. His graves keep giving up soldiers.',
      blurb: 'Morvath was the island\'s last king, and he would not stay buried. From a throne of hooded statues in the Necropolis he calls the dead out of every grave on the island. Each season of his reign, the graves give up more of them.',
      cardRules: ['The Necropolis.', 'Undead rise across the island in growing waves and hunt you from stage 4.', 'Each standing Cursed Graveyard adds to every wave.'],
      mapRule: 'The Necropolis. Undead rise across the island in growing waves and hunt you from stage 4. Each standing Cursed Graveyard adds to every wave.',
      gateChip: 'Fight anytime',
      recommended: [{ character: 'warden', reason: 'holds the waves' }, { character: 'pyromancer', reason: 'fire through crowds' }],
      recommendedNote: 'Morvath is immune to Poison and Shadow.',
      hardMatchup: null,
      matchupReasons: { warden: 'Cleave holds the undead waves', pyromancer: 'fire through crowds' },
      expertRule: 'Undying: rises once at 50 % HP unless all 4 Cursed Graveyards fall',
      expertName: 'Undying',
      length: '30-45 min', lengthExpert: '60-90 min',
      tracker: { chips: ['UNSEEN', 'AWAKE'], glyph: 'grave', counter: '0/3', counterExpert: '0/4', counterLabel: 'Cursed Graveyards destroyed' },
      arrival: 'You reach the Hunter\'s Camp. Beyond the Heartland, Morvath, the Lich King, raises his dead.',
      stageLines: ['Morvath stirs on his throne.', 'Morvath\'s shadow spreads.', 'Wraiths rise among the dead.', 'The dead hunt you now.', 'Bells toll in empty villages.', 'The Necropolis swallows the sky.'],
      objectiveLines: ['Find Morvath\'s lair (Intel n/3)', 'Slay Morvath'], objectiveSecond: 'Cursed Graveyards destroyed n/3',
      gateLine: 'No gate. 2 Cursed Graveyards stand: +2 undead in every wave.',
      victoryBanner: ['MORVATH FALLS', 'The dead lie down again.'],
      lossLine: 'The dead outnumber the living. Morvath rules a silent island.',
      rumorLines: ['The dead walk out of the Necropolis, {direction} of here, past {region}.', 'Hunters saw grave-mist rising in three places. I marked them on your map.', 'His throne sits deep in the Necropolis, ringed in black stone. Don\'t go alone.']
    },
    glacius: {
      id: 'glacius', def: 'boss.glacius', name: 'Glacius, the Rimeback', shortName: 'Glacius', title: 'the Rimeback',
      art: 'glacius', docSprite: 'boss_2', color: '#8FE6FF', accent: '#8FE6FF', hunt: 'hunt-glacius', colorName: 'frost cyan',
      style: 'FORTRESS', biome: 'The Frozen Wastes', level: 15, levelExpert: 20, maxHp: 484, maxHpExpert: 632,
      gate: 'INVULNERABLE_UNTIL 3 Frost Obelisks', structures: '3 Frost Obelisks', structureName: 'Frost Obelisk', escalation: 'Hardened Scales',
      defense: 'Armor 10, Guard 3-8 (+5 Glaciate), Thorny 2', disposition: 'Hostile (dormant until seen or hit)',
      lore: 'Little blood under a great deal of ice. The cold walks a step ahead of it.',
      blurb: 'Glacius is old, slow and mostly scale: a lizard the size of a barn that has grown armor for a thousand winters. There is little blood under all that ice, but the cold walks a step ahead of it. Three standing stones of frost keep it from harm.',
      cardRules: ['The Frozen Wastes.', 'Invulnerable until 3 Frost Obelisks fall (Chilled aura, 2 Frost Owlbear guards each).', 'Its scales harden every stage.'],
      mapRule: 'The Frozen Wastes. Invulnerable until 3 Frost Obelisks fall (Chilled aura, 2 Frost Owlbear guards each). Its scales harden every stage.',
      gateChip: 'Invulnerable until 3 Frost Obelisks fall',
      recommended: [{ character: 'pyromancer', reason: 'fire ignores Armor and hits its weakness' }, { character: 'ranger', reason: 'big shots beat Guard; range avoids Thorny and Cold Presence\'s adjacent damage' }],
      recommendedNote: null,
      hardMatchup: { character: 'warden', reason: 'all-physical damage into Armor 10 + Guard' },
      matchupReasons: { pyromancer: 'fire ignores Armor and hits its weakness', ranger: 'big shots beat Guard; range avoids Thorny and Cold Presence\'s adjacent damage' },
      expertRule: 'Rime Shell: immune for 3 turns at 66 % and 33 % HP, calls 2 Frost Owlbears; 4 obelisks',
      expertName: 'Rime Shell',
      length: '30-45 min', lengthExpert: '60-90 min',
      tracker: { chips: ['WARDED', 'OPEN'], glyph: 'obelisk', counter: '1/3', counterExpert: '1/4', counterLabel: 'Frost Obelisks destroyed' },
      arrival: 'You reach the Hunter\'s Camp. Beyond the Heartland, Glacius, the Rimeback, sleeps behind three stones of frost.',
      stageLines: ['Frost creeps out of the Frozen Wastes.', 'Glacius\'s scales harden.', 'Rivers freeze in their beds.', 'Snow falls in high summer.', 'The cold reaches the Heartland.', 'The island locks in ice.'],
      objectiveLines: ['Shatter the Frost Obelisks n/3', 'Slay Glacius'], objectiveSecond: null,
      gateLine: 'Warded: immune while 2 Frost Obelisks stand.', gateLine2: 'Hardened Scales: Guard 7 (stage 5).',
      victoryBanner: ['GLACIUS FALLS', 'The thaw begins.'],
      lossLine: 'Winter never ends. The island sleeps under Glacius\'s ice.',
      rumorLines: ['Summer stops at the Frozen Wastes, {direction} of here, past {region}.', 'Three stones of frost keep it from harm. I marked where they were seen.', 'Its den is a ring of ice at the heart of the Wastes. Bring fire.']
    },
    pyraxis: {
      id: 'pyraxis', def: 'boss.pyraxis', name: 'Pyraxis, the Hoard Tyrant', shortName: 'Pyraxis', title: 'the Hoard Tyrant',
      art: 'pyraxis', docSprite: 'boss_1', color: '#FF7A1F', accent: '#FF7A1F', hunt: 'hunt-pyraxis', colorName: 'ember orange',
      style: 'GREED', biome: 'The Ember Peaks', level: 15, levelExpert: 20, maxHp: 1286, maxHpExpert: 1681,
      gate: 'NONE', structures: 'none: the Dragon\'s Hoard', structureName: null, escalation: 'Greed raids, scorched fountains',
      defense: 'the largest HP, Fire res 1', disposition: 'Passive while ASLEEP; Hostile when AWAKE, RAIDING or WRATHFUL',
      lore: 'It sleeps on a hoard scattered across the island, and it counts every coin.',
      blurb: 'Pyraxis scattered its hoard across the island to tempt the greedy, and it knows every coin. Each chest a stranger opens feeds its Greed. When Greed boils over, it flies out to take its gold back, in fire.',
      cardRules: ['The Ember Peaks. ×1.5 chests and ×1.25 gold.', 'Every chest feeds its Greed; at 8, 16 and 24 it raids you.', 'From stage 5 it scorches fountains.'],
      mapRule: 'The Ember Peaks. ×1.5 chests and ×1.25 gold. Every chest feeds its Greed; at 8, 16 and 24 it raids you. From stage 5 it scorches fountains.',
      gateChip: 'Sleeps on its hoard',
      recommended: [{ character: 'warden', reason: 'outlasts raids' }, { character: 'ranger', reason: 'kites the breath' }],
      recommendedNote: null,
      hardMatchup: { character: 'pyromancer', reason: 'Pyraxis resists fire: Kindling lets half through until it turns Molten at 50 % HP' },
      matchupReasons: { warden: 'outlasts raids', ranger: 'kites the breath' },
      expertRule: '4 raids (Greed 8 / 16 / 24 / 32); Fire Imps guard the hoard',
      expertName: '4 raids',
      length: '30-45 min', lengthExpert: '60-90 min',
      tracker: { chips: ['ASLEEP', 'RAID', 'AWAKE', 'WRATH'], glyph: 'coin', counter: '9/16', counterLabel: 'Greed / next raid threshold' },
      arrival: 'You reach the Hunter\'s Camp. Beyond the Heartland, Pyraxis, the Hoard Tyrant, sleeps on its gold and counts every coin.',
      stageLines: ['Pyraxis dreams of its gold.', 'Smoke rises over the Ember Peaks.', 'Ash falls like snow.', 'Pyraxis turns in its sleep.', 'Pyraxis wakes. The springs begin to boil.', 'The sky burns over the island.'],
      // §12.9 (decision 18): the tracker line carries no Greed detail (the boss tracker shows Greed / next threshold)
      objectiveLines: ['Find Pyraxis\'s lair (Intel n/3)', 'Slay Pyraxis'], objectiveSecond: null,
      gateLine: 'Asleep: wakes if hit, if a hoard chest opens within 6 cells, or at stage 5. Greed 11: next raid at 16.',
      victoryBanner: ['PYRAXIS FALLS', 'Its hoard is yours.'],
      lossLine: 'Pyraxis gathers its hoard from the ashes of every village.',
      rumorLines: ['Smoke rises over the Ember Peaks, {direction} of here, past {region}.', 'Its hoard glints in the Peaks. I\'ve marked where.', 'It sleeps in a crater ringed by basalt. Every chest you open, it hears.']
    },
    gleaming: {
      id: 'gleaming', def: 'boss.gleaming_one', name: 'The Gleaming One', shortName: 'Gleaming', title: '',
      art: 'gleaming_one', docSprite: 'boss_4', color: '#F7D25C', accent: '#9A6BFF', hunt: 'hunt-gleaming', colorName: 'radiant gold, violet accent',
      style: 'SPREAD', biome: 'The Gleaming Rift', level: 15, levelExpert: 20, maxHp: 967, maxHpExpert: 1264,
      gate: 'ABSENT_UNTIL 3 Anchor Eyes', structures: '3 Anchor Eyes', structureName: 'Anchor Eye', escalation: 'Radiant Tendrils convert creatures',
      defense: 'Radiance: -4 % damage per living tendril, at most 16 % (Expert 24 %)', disposition: 'Hostile once manifested',
      lore: 'A star fell and opened an eye. Whatever its light touches, it keeps.',
      blurb: 'A star fell into the Rift and opened an eye. The Anchor Eyes hold the Gleaming One half outside the world, where nothing can hurt it, while its Radiant Tendrils reach through and turn whatever they touch. To kill it, you must open the door.',
      cardRules: ['The Gleaming Rift.', 'It appears only when 3 Anchor Eyes fall.', 'Radiant Tendrils spread and turn creatures into Illuminated hunters.'],
      mapRule: 'The Gleaming Rift. It appears only when 3 Anchor Eyes fall. Radiant Tendrils spread and turn creatures into Illuminated hunters.',
      gateChip: 'Appears when 3 Anchor Eyes fall',
      recommended: [{ character: 'ranger', reason: 'cuts tendrils from range' }, { character: 'pyromancer', reason: 'burns Illuminated packs' }],
      recommendedNote: null,
      hardMatchup: null,
      matchupReasons: { ranger: 'cuts tendrils from range', pyromancer: 'burns Illuminated packs' },
      expertRule: 'Tendrils convert at radius 4 from the start, up to 16; 4 Anchor Eyes',
      expertName: 'radius 4, 16 tendrils',
      length: '30-45 min', lengthExpert: '60-90 min',
      tracker: { chips: ['ABSENT', 'RISEN'], glyph: 'eye', counter: '2/3', counterExpert: '2/4', counterLabel: 'Anchor Eyes destroyed' },
      arrival: 'You reach the Hunter\'s Camp. Beyond the Heartland, a fallen star stares out of the Gleaming Rift.',
      stageLines: ['Radiant tendrils break the ground.', 'The light spreads.', 'Creatures turn their faces to the Rift.', 'Night no longer falls.', 'The Gleaming One\'s gaze widens.', 'Everything gleams.'],
      objectiveLines: ['Destroy the Anchor Eyes n/3', 'Slay The Gleaming One'], objectiveSecond: null,
      gateLine: 'Radiance: takes 16 % less damage (4 tendrils live).',
      victoryBanner: ['THE GLEAMING ONE FALLS', 'The light goes out.'],
      lossLine: 'Every creature and every stone now gleams. The island looks back at you with one eye.',
      rumorLines: ['The Gleaming Rift opened {direction} of here, past {region}.', 'Three great eyes hold it outside the world. Here is where they were seen.', 'Its heart lies in the deepest crack of the Rift. Close your eyes when it stares.']
    }
  };
  D.bossList = D.bossOrder.map(function (id) { return D.bosses[id]; });

  // The Random card (§2 S3)
  D.random = {
    name: 'Random', line: 'Let fate pick your quarry.', rule: 'The boss is drawn when the hunt begins and revealed by a card flip.',
    bonus: 'Hunter\'s Gamble: +10 % XP and gold.', timer: '1,200 turns · 6 stages', timerExpert: '2,400 turns · 6 stages',
    recommended: 'Any hero.', cycle: ['#3BA7B5', '#8FE6FF', '#FF7A1F', '#F7D25C'], cycleSeconds: 1, art: 'random_card_back'
  };
  // Standard and Expert hunts (§2 S3, §3)
  D.modes = {
    standard: { name: 'Standard', maxTurns: 1200, stages: 6, stageTurns: 200, timer: '1,200 turns · 6 stages', bossLevel: 15, levelCap: 15, xpRate: 0.8, length: '30-45 min' },
    expert: { name: 'Expert', maxTurns: 2400, stages: 6, stageTurns: 400, timer: '2,400 turns · 6 stages', bossLevel: 20, levelCap: 20, xpRate: 0.7, length: '60-90 min',
      toggle: 'EXPERT HUNT', key: 'X',
      tooltip: ['2,400 turns', 'a 128 × 128 island with ring R4', 'level cap 20, boss level 20', 'XP ×0.7 instead of ×0.8 (the hunt XP rate)',
        '4 boss structures', 'more champions', 'faster escalation', 'one Expert rule per boss', '60-90 minutes'] }
  };
  D.firstHuntHint = 'First hunt? Try Morvath with the Warden.';
  D.seed = { collapsed: 'Seed: random', format: '8 hex digits (7F3A-92C1)' };

  /* ------------------------------------------------------------------ characters (§5, §2 S4) */
  D.characterOrder = ['warden', 'ranger', 'pyromancer'];
  D.characters = {
    warden: {
      id: 'warden', def: 'character.warden', name: 'Warden', art: 'warden', resource: 'Energy',
      fantasy: 'a shield-bearing veteran who outlasts', difficulty: 1, difficultyWord: 'Easy',
      difficultyLine: 'Forgiving: tough, heals by fighting, survives one killing blow.',
      attributes: { str: 7, dex: 5, int: 5, wil: 5, vit: 8 }, extra: 'Attack +4',
      growth: { hp: 2.5, pool: 0.5 }, focus: { name: 'Bulwark', text: 'STR 2 : DEX 1 : VIT 2' },
      vitalsLine: 'HP 73 · Energy 15 (+5.5 per 10 turns) · +2.5 HP and +0.5 Energy a level',
      l1: { maxHp: 73, pool: 15, regen: 5.5, hpRegen: 0, attack: 11, spellPower: 0, armor: 3, armorPct: 15, evasion: 0, crit: 10, critDamage: 2, mainHit: 21.8, mainHitLine: 'One Sword Strike deals 21.8 ((6 + 11) × 1.28).' },
      basicAttack: { name: 'Sword Strike', id: 'skill.swordbasic', short: 'Sword (melee)', base: 6, crit: 5, range: 1 },
      abilities: [
        { level: 1, id: 'shield_bash', name: 'Shield Bash', type: 'active', school: 'martial', band: 'Standard', cost: 2, costText: '2 Energy', cd: 2, range: '1 · one enemy (corner rule)', short: 'strike + Stunned 1', start: true,
          effect: 'Strike ×1.0, crit 5 %, then Stunned ×1 (the target skips its next turn). Boss-rank enemies are immune ("Unaffected").', example: '21.8 + stun' },
        { level: 3, id: 'bloodthirst', name: 'Bloodthirst', type: 'passive', school: 'martial', short: 'heal on basic hits',
          effect: 'Each basic hit that removes HP heals you 15 % of the HP it removed (at least 1). Abilities, damage-over-time and reactions do not count.', example: 'hit 25.8 → +3.9 HP' },
        { level: 5, id: 'charge', name: 'Charge', type: 'active', school: 'martial', band: 'Standard', cost: 3, costText: '3 Energy', cd: 4, range: '1-4 · a visible enemy in line of sight', short: 'dash up to 4 cells in a line and strike',
          effect: 'Dash along the straight line toward the target and stop in the cell next to it, then strike ×1.5, crit 10 %. If already adjacent, the Warden only strikes. Refusal (free): "The way is blocked."', example: '44.1' },
        { level: 8, id: 'second_wind', name: 'Second Wind', type: 'passive', school: 'martial', short: 'first lethal hit leaves you at 1 HP; recharges at fountains',
          effect: 'The first damage that would kill you leaves you at 1 HP, and for the rest of that round nothing can take you below 1 HP. It stays spent until you drink from a fountain.', example: '—' },
        { level: 11, id: 'cleave', name: 'Cleave', type: 'active', school: 'martial', band: 'Standard', cost: 3, costText: '3 Energy', cd: 3, range: 'self · all 8 adjacent cells', short: 'strike every adjacent hostile',
          effect: 'Strike ×0.8 on every adjacent enemy, crit 5 %; diagonal cells obey the corner rule. With no enemy adjacent it is refused for free ("No enemy in reach.").', example: '35.8 per target' }
      ],
      kit: { worn: ['sword', 'round_shield', 'scale_mail'], bag: [{ id: 'health_potion', n: 2 }, { id: 'bread', n: 2 }], line: 'Sword · Round Shield · Scale Mail · 2 Health Potions · 2 Bread' },
      hotbar: { 1: 'shield_bash', 8: 'bread', 9: 'health_potion' },
      autoAllocation: 'L2 STR VIT · L3 DEX STR · L4 VIT STR · L5 VIT DEX · L6 STR VIT …'
    },
    ranger: {
      id: 'ranger', def: 'character.ranger', name: 'Ranger', art: 'ranger', resource: 'Energy',
      fantasy: 'hunter who never lets prey close', difficulty: 2, difficultyWord: 'Medium',
      difficultyLine: 'Must keep distance; weak when cornered.',
      attributes: { str: 5, dex: 8, int: 5, wil: 5, vit: 7 }, extra: null,
      growth: { hp: 1.5, pool: 0.5 }, focus: { name: 'Sharpshooter', text: 'STR 1 : DEX 3 : VIT 1' },
      vitalsLine: 'HP 68 · Energy 15 (+5.5 per 10 turns) · +1.5 HP and +0.5 Energy a level',
      l1: { maxHp: 68, pool: 15, regen: 5.5, hpRegen: 0, attack: 7, spellPower: 0, armor: 1, armorPct: 5, evasion: 4, dex: 9, crit: 14, critDamage: 2, mainHit: 17.4, mainHitLine: 'One shot deals 17.4 ((5 + 7) × 1.45).' },
      basicAttack: { name: 'Shoot', id: 'skill.shoot', short: 'Short Bow (ranged)', base: 5, crit: 5, range: 5 },
      abilities: [
        { level: 1, id: 'aimed_shot', name: 'Aimed Shot', type: 'active', school: 'martial', band: 'Minor', cost: 2, costText: '2 Energy', cd: 2, range: '6 · one enemy in line of sight', short: 'shot ×1.4, crit 30 %', start: true,
          effect: 'Shot ×1.4, crit 30 % (+DEX %, +Crit Chance).', example: '24.4, crit 39 %' },
        { level: 3, id: 'disengage', name: 'Disengage', type: 'active', school: 'arcane', band: 'Minor', cost: 2, costText: '2 Energy', cd: 5, range: '2-3 · a free cell in view; needs an adjacent enemy', short: 'leap away from an adjacent enemy, then Agility ×4',
          effect: 'Leap onto the aimed cell (over creatures, not walls), then gain Agility ×4: +4 DEX, losing 1 per turn. With no enemy adjacent it is refused for free ("No enemy close enough.").', example: 'next shot 21.7 → 24.5' },
        { level: 5, id: 'poison_arrow', name: 'Poison Arrow', type: 'active', school: 'martial', band: 'Standard', cost: 3, costText: '3 Energy', cd: 2, range: '6 · one enemy in line of sight', short: 'shot ×0.8 + Poisoned ×4',
          effect: 'Shot ×0.8, crit 5 %, then Poisoned ×4: 2 Poison per stack per turn × (1 + DEX × 4 %). Poison ignores Armor.', example: '21.8 + 31.2 poison' },
        { level: 7, id: 'keen_eye', name: 'Keen Eye', type: 'passive', school: 'martial', short: 'Crit Chance +5 %, Crit Damage +0.25',
          effect: 'Crit Chance +5 %, Crit Damage +0.25 (×2 → ×2.25).', example: 'basic crit 26 % at L7' },
        { level: 9, id: 'fleet_footed', name: 'Fleet-footed', type: 'passive', school: 'martial', short: 'Evasion +8 %',
          effect: 'Evasion +8 %. Evasion dodges single-target hostile skills; areas and damage-over-time cannot be dodged; the cap is 50 %.', example: 'Evasion 4 → 12 %' },
        { level: 12, id: 'volley', name: 'Volley', type: 'active', school: 'martial', band: 'Standard', cost: 3, costText: '3 Energy', cd: 4, range: '6 · any cell in view and in line of sight', short: 'arrow rain on 3×3: shot ×1.0 each',
          effect: 'An arrow rain on a 3×3 area: shot ×1.0 to every enemy in it, crit 5 %.', example: '50.4 per target' }
      ],
      kit: { worn: ['short_bow', 'leather_armor', 'cloak'], bag: [{ id: 'health_potion', n: 2 }, { id: 'raw_meat', n: 2 }], line: 'Short Bow · Leather Armor · Cloak · 2 Health Potions · 2 Raw Meat' },
      hotbar: { 1: 'aimed_shot', 8: 'raw_meat', 9: 'health_potion' },
      autoAllocation: 'L2 DEX STR · L3 DEX VIT · L4 DEX DEX · L5 STR DEX · L6 VIT DEX …'
    },
    pyromancer: {
      id: 'pyromancer', def: 'character.pyromancer', name: 'Pyromancer', art: 'pyromancer', resource: 'Mana',
      fantasy: 'glass cannon who sets the world on fire', difficulty: 3, difficultyWord: 'Hard',
      difficultyLine: 'Lowest HP, mana-starved, must position for area spells.',
      attributes: { str: 5, dex: 5, int: 8, wil: 6, vit: 6 }, extra: null,
      growth: { hp: 0.5, pool: 1 }, focus: { name: 'Inferno', text: 'INT 3 : WIL 1' },
      vitalsLine: 'HP 58 · Mana 28 (+3.25 per 10 turns) · +0.5 HP and +1 Mana a level',
      l1: { maxHp: 58, pool: 28, regen: 3.25, hpRegen: 0, attack: 4, spellPower: 3, armor: 0, armorPct: 0, evasion: 0, int: 11, crit: 10, critDamage: 2, mainHit: 14.0, mainHitLine: 'Throw Flame deals 14.0 ((6 + 3) × 1.55); a Fists bump deals 8.4.' },
      basicAttack: { name: 'Fists', id: 'skill.fists', short: 'Staff bump (weak): Throw Flame is your real attack', base: 3, crit: 0, range: 1 },
      abilities: [
        { level: 1, id: 'throw_flame', name: 'Throw Flame', type: 'active', school: 'fire', band: 'Minor', cost: 3, costText: '3 Mana', cd: 0, range: '6 · one enemy in line of sight', short: '6 Fire at range 6', start: true,
          effect: '6 Fire, crit 5 %.', example: '14.0' },
        { level: 2, id: 'kindling', name: 'Kindling', type: 'passive', school: 'fire', short: 'Fire hits add Burn ×1; Fire resistance counts at most 50 %',
          effect: 'Each hit of your Fire abilities applies Burn ×1. All Fire damage you deal treats the target\'s Fire resistance above 50 % as 50 %.', example: '+3.3 Burn per hit' },
        { level: 4, id: 'fireball', name: 'Fireball', type: 'active', school: 'fire', band: 'Standard', cost: 5, costText: '5 Mana', cd: 2, range: '6 · any cell in view and in line of sight', short: '3×3 blast: 8 Fire each + Burn ×2',
          effect: 'A 3×3 blast: 8 Fire to each enemy (area ×0.7), then Burn ×2, which is ×3 with Kindling. Crit 10 %.', example: '17.6 per target + 21.6 Burn' },
        { level: 6, id: 'blink', name: 'Blink', type: 'active', school: 'arcane', band: 'Standard', cost: 5, costText: '5 Mana', cd: 3, range: '6 · a free walkable cell in view', short: 'teleport onto a cell in view',
          effect: 'Teleport onto the aimed cell.', example: '—' },
        { level: 8, id: 'ember_skin', name: 'Ember Skin', type: 'passive', school: 'fire', short: 'adjacent attackers who hurt you gain Burn ×2',
          effect: 'When an adjacent enemy\'s basic attack removes HP from you, the attacker gains Burn ×2, scaled by your INT.', example: '12.6 Burn per hit taken' },
        { level: 10, id: 'flame_wall', name: 'Flame Wall', type: 'active', school: 'fire', band: 'Major', cost: 7, costText: '7 Mana', cd: 6, range: '6 · any walkable cell in view', short: '3×3 burning ground for 4 turns',
          effect: '3×3 burning ground for 4 turns. Every enemy that starts its turn on a burning cell takes 8 Fire × (1 + INT × 5 %). It never hurts you.', example: '18 per tick' },
        { level: 12, id: 'fire_storm', name: 'Fire Storm', type: 'active', school: 'fire', band: 'Grand', cost: 11, costText: '11 Mana', cd: 5, range: '6 · any cell in view and in line of sight', short: '5×5 blast: 16 Fire each + Burn ×2',
          effect: 'A 5×5 blast: 16 Fire to each enemy (area ×0.7), then Burn ×2, which is ×3 with Kindling. Crit 5 %.', example: '52.1 per target + 28.8 Burn' }
      ],
      kit: { worn: ['magic_staff', 'robe', 'wizard_hat'], bag: [{ id: 'mana_tonic', n: 2 }, { id: 'health_potion', n: 1 }], line: 'Magic Staff · Robe · Wizard Hat · 2 Mana Tonics · 1 Health Potion' },
      hotbar: { 1: 'throw_flame', 7: 'mana_tonic', 9: 'health_potion' },
      autoAllocation: 'L2 INT INT · L3 WIL INT · L4 INT INT · L5 WIL INT …'
    }
  };
  D.characterList = D.characterOrder.map(function (id) { return D.characters[id]; });
  // §2 S4: the short ability lines of the Ranger and the Pyromancer are proposed here (§2 prints only the Warden's).
  D.abilityIndex = {};
  D.characterList.forEach(function (c) { c.abilities.forEach(function (a) { a.character = c.id; D.abilityIndex[a.id] = a; }); });
  // §17.6 / §5.7 school plate tints
  D.schools = { martial: '#C8C2B8', fire: '#FF801A', arcane: '#D27DFF' };

  /* ------------------------------------------------------------------ items (§9.7 kit at Common item level 1; §9.9-9.10) */
  D.items = {
    sword: { id: 'sword', name: 'Sword', type: 'Sword', slot: 'Right hand', hands: 'one', rarity: 'common', itemLevel: 1, lines: ['+3 Attack', 'Strength weapon · grade B', 'Basic attack: Sword Strike · melee', '6 Slashing · crit 5%'] },
    round_shield: { id: 'round_shield', name: 'Round Shield', type: 'Round Shield', slot: 'Left hand', rarity: 'common', itemLevel: 1, lines: ['+4 Max Health', '+1 Armor'] },
    scale_mail: { id: 'scale_mail', name: 'Scale Mail', type: 'Scale Mail', slot: 'Chest', rarity: 'common', itemLevel: 1, lines: ['+8 Max Health', '+2 Armor'] },
    short_bow: { id: 'short_bow', name: 'Short Bow', type: 'Short Bow', slot: 'Right hand', hands: 'two', rarity: 'common', itemLevel: 1, lines: ['+3 Attack', '+1 Dexterity', 'Dexterity weapon · grade A', 'Basic attack: Shoot · range 5', '5 Slashing · crit 5%'] },
    leather_armor: { id: 'leather_armor', name: 'Leather Armor', type: 'Leather Armor', slot: 'Chest', rarity: 'common', itemLevel: 1, lines: ['+8 Max Health', '+1 Armor', '+2% Evasion'] },
    cloak: { id: 'cloak', name: 'Cloak', type: 'Cloak', slot: 'Cape', rarity: 'common', itemLevel: 1, lines: ['+4 Max Health', '+2% Evasion'] },
    magic_staff: { id: 'magic_staff', name: 'Magic Staff', type: 'Magic Staff', slot: 'Right hand', hands: 'two', rarity: 'common', itemLevel: 1, lines: ['+3 Spell Power', '+1 Intelligence', '+2 Max Mana', 'Basic attack: Fists · melee', '3 Slashing · crit 0%'] },
    robe: { id: 'robe', name: 'Robe', type: 'Robe', slot: 'Chest', rarity: 'common', itemLevel: 1, lines: ['+5 Max Health', '+1 Intelligence', '+3 Max Mana', '+0.5 Mana Regen'] },
    wizard_hat: { id: 'wizard_hat', name: 'Wizard Hat', type: 'Wizard Hat', slot: 'Head', rarity: 'common', itemLevel: 1, lines: ['+1 Intelligence', '+2 Max Mana'] },
    health_potion: { id: 'health_potion', name: 'Health Potion', kind: 'consumable', rarity: 'common', stack: 5, value: 12, effect: 'heals 30 % of Max HP now', verb: 'Drink', refusal: 'Already at full health.', docSprite: 'Monster_17' },
    energy_tonic: { id: 'energy_tonic', name: 'Energy Tonic', kind: 'consumable', rarity: 'common', stack: 5, value: 14, effect: 'restores 30 % of the pool now', verb: 'Drink', docSprite: 'Monster_18' },
    mana_tonic: { id: 'mana_tonic', name: 'Mana Tonic', kind: 'consumable', rarity: 'common', stack: 5, value: 14, effect: 'restores 30 % of the pool now', verb: 'Drink', docSprite: 'Monster_18', art: 'energy_tonic' },
    bread: { id: 'bread', name: 'Bread', kind: 'food', rarity: 'common', stack: 9, value: 3, heal: 10, effect: 'Eat: heals 10% of Max HP over 5 turns.' },
    raw_meat: { id: 'raw_meat', name: 'Raw Meat', kind: 'food', rarity: 'common', stack: 9, value: 4, heal: 15, effect: 'Eat: heals 15% of Max HP over 5 turns.' }
  };
  D.rarities = { common: '#B3B3B3', uncommon: '#4DCC4D', rare: '#4D8CF2', epic: '#B359E6', legendary: '#FF991A' };

  /* ------------------------------------------------------------------ XP (§6.4) */
  D.xpToNext = { 1: 50, 2: 54, 3: 57, 4: 61, 5: 66, 6: 70, 7: 75, 8: 80, 9: 86, 10: 92, 11: 98, 12: 105, 13: 113, 14: 120, 15: 129, 16: 138, 17: 148, 18: 158, 19: 169 };

  /* ------------------------------------------------------------------ scenarios (§15.9) */
  // stage of a turn: 200-turn stages on Standard (stage 3 starts at turn 400, §3)
  D.stageOf = function (turn, expert) { return Math.min(6, Math.floor(turn / (expert ? 400 : 200)) + 1); };
  D.scenarios = {
    A: {
      id: 'A', label: 'A (default): Standard vs Glacius, Warden L7', boss: 'glacius', mode: 'standard', expert: false, seed: '7F3A-92C1',
      turn: 412, maxTurns: 1200, stage: 3, stages: 6, turnsLeft: 788, corruptionText: 'CORRUPTION 412/1200', stageText: 'STAGE 3/6',
      lairIntel: 2, structures: { done: 1, total: 3, name: 'Frost Obelisks' }, gateChip: 'WARDED', trackerCounter: '1/3',
      // §6.8's Bulwark cycle at L7 (STR +5, DEX +2, VIT +5): Max HP 30 + 15 (levels) + 12 STR + 39 VIT + 12 kit = 108
      character: 'warden', level: 7, xp: 45, xpNext: 75, hp: 71, maxHp: 108, pool: 9, maxPool: 18, resource: 'Energy', gold: 137,
      attributes: { str: 12, dex: 7, int: 5, wil: 5, vit: 13 },   // base values; Chilled 2 lowers DEX to 5 for now (§7.11)
      chilledDex: 2, nextLevel: 'DEX, STR',   // §6.8: L8's two points (the allocator run two points ahead)
      kit: 'starting kit (Sword, Round Shield, Scale Mail)', attack: 11, armor: 3,
      region: { name: 'Stonewatch Fells', ring: 'R2', biome: 'Stonebarrow Highlands', exclusive: false },
      hotbar: [
        // Charge cools: "READY IN 2" (§15.9 SKILLS; cooldown 4, so 2 of its 4 turns are left)
        { slot: 1, ability: 'shield_bash' }, { slot: 2, ability: 'charge', cooldown: { turns: 2, done: 0.5 } },
        { slot: 8, item: 'bread', count: 2 }, { slot: 9, item: 'health_potion', count: 3 }
      ],
      conditions: [
        { id: 'nourished', chip: 'NOURISHED 3', name: 'Nourished', value: 3, unit: 'turns' },
        { id: 'chilled', chip: 'CHILLED 2', name: 'Chilled', value: 2, unit: 'stacks' }
      ],
      inView: [
        { id: 'ogre_brute', name: 'Ogre Brute', disposition: 'hostile', state: 'HUNTING YOU', level: 8, rank: 'Strong', chip: 'ATK 9', stripe: 'disp-hostile' },
        { id: 'owlbear', name: 'Owlbear', disposition: 'passive', state: 'PASSIVE', level: 7, rank: 'Standard', hp: 101, maxHp: 101, maul: 9, xp: 7, distance: 3, chip: 'PASSIVE', stripe: 'disp-passive',
          drops: 'Raw Meat 90% · Honeycomb 15% · gold 60% · gear 8%' },
        { id: 'skull_spider', name: 'Skull Spider', disposition: 'hostile', state: 'SEARCHING', chip: '?', stripe: 'warning' }
      ],
      tracker: [
        { kind: 'hunt', text: '◆ Shatter the Frost Obelisks 1/3' },
        { kind: 'ready', text: '? Return to Huntmaster Kessa' },
        { kind: 'quest', text: 'Iron Ore 2/4' }
      ],
      quests: { ready: 'Thin the Owlbears (Huntmaster Kessa, Fernhollow Wood)', active: ['Ore for the Forge (Old Miner Bram, Stonewatch Fells): Iron Ore 2/4'] },
      stageBanner: ['STAGE 3 OF 6', 'Rivers freeze in their beds.', '800 turns left'],
      nextStage: 'Stage 4 in 188 turns: Glacius\'s scales harden (Guard 6).',
      runStartLog: ['You reach the Hunter\'s Camp. Beyond the Heartland, Glacius, the Rimeback, sleeps behind three stones of frost.', '1,200 turns remain.']
    },
    B: {
      id: 'B', label: 'B: Pyraxis, Ranger L10, the raid', boss: 'pyraxis', mode: 'standard', expert: false, seed: 'B41D-0E77' /* illustrative */,
      turn: 690, maxTurns: 1200, stage: 4, stages: 6, turnsLeft: 510, corruptionText: 'CORRUPTION 690/1200', stageText: 'STAGE 4/6',
      greed: 15, greedNext: 16, trackerCounter: '15/16', gateChip: 'ASLEEP',
      lairIntel: 2 /* illustrative */, character: 'ranger', level: 10, xp: 40 /* illustrative */, xpNext: 92,
      // kit-only L10 Ranger (§5.6: STR 9, DEX 20, VIT 10): Max HP 94.5 shown 95, Energy 19.5 shown 20; current values illustrative
      hp: 63, maxHp: 95, pool: 11, maxPool: 20, resource: 'Energy', gold: 212 /* illustrative */,
      attributes: { str: 9, dex: 20, int: 5, wil: 5, vit: 10 },
      region: { name: 'Coldwell Crags', ring: 'R3', biome: 'Stonebarrow Highlands', exclusive: false } /* illustrative */,
      hotbar: [
        { slot: 1, ability: 'aimed_shot' }, { slot: 2, ability: 'disengage' }, { slot: 3, ability: 'poison_arrow' },
        { slot: 8, item: 'raw_meat', count: 2 }, { slot: 9, item: 'health_potion', count: 2 }
      ],
      passives: ['keen_eye', 'fleet_footed'],
      conditions: [],
      raid: { warning: ['PYRAXIS IS COMING', 'It lands in 5 turns.'], chip: 'Raid in 3 turns', lairSide: 'east' },
      tracker: [{ kind: 'hunt', text: '◆ Find Pyraxis\'s lair (Intel 2/3)' }]   // Greed 15/16 is the boss tracker's counter
    },
    C: {
      id: 'C', label: 'C: Morvath, Pyromancer L9, turn 1,090 (past 90 %)', boss: 'morvath', mode: 'standard', expert: false, seed: '0C9E-55A2' /* illustrative */,
      turn: 1090, maxTurns: 1200, stage: 6, stages: 6, turnsLeft: 110, corruptionText: 'CORRUPTION 1090/1200', stageText: 'STAGE 6/6',
      past90: true, vignette: true, lairIntel: 3 /* illustrative */, gateChip: 'AWAKE', trackerCounter: '1/3' /* illustrative */,
      character: 'pyromancer', level: 9, xp: 30 /* illustrative */, xpNext: 86,
      // kit-only L9 Pyromancer (§5.6 pattern: INT 23, WIL 10): Max HP 62, Mana 48; current values illustrative
      hp: 40, maxHp: 62, pool: 21, maxPool: 48, resource: 'Mana', gold: 164 /* illustrative */,
      attributes: { str: 5, dex: 5, int: 23, wil: 10, vit: 6 },
      region: { name: 'The Necropolis', ring: 'R3', biome: 'Necropolis', exclusive: true },   // §10.3: an exclusive region keeps its fixed name
      hotbar: [
        { slot: 1, ability: 'throw_flame' }, { slot: 2, ability: 'fireball' }, { slot: 3, ability: 'blink' },
        { slot: 7, item: 'mana_tonic', count: 1 }, { slot: 9, item: 'health_potion', count: 1 }
      ],
      aiming: 'fireball', aimingAt: 'a wave of undead',
      conditions: [],
      tracker: [{ kind: 'hunt', text: '◆ Slay Morvath' }],
      note: 'Deliberately far behind §6.11\'s pace (L9 comes about turn 560): the over-rested hunt that ends CORRUPTED.',
      corruptedLines: ['THE WORLD IS CORRUPTED', 'The dead outnumber the living. Morvath rules a silent island.', 'Too late! The world is already lost.']
    }
  };
  D.scenario = function (id) { return D.scenarios[id || 'A']; };

  /* ------------------------------------------------------------------ settings defaults (§15.8) */
  D.settings = {
    tabs: ['Video', 'Audio', 'Interface', 'Gameplay', 'Controls'],
    video: [
      { name: 'Window mode', options: ['Maximized', 'Fullscreen', 'Windowed'], value: 'Maximized' },
      { name: 'UI scale', options: ['Auto', '×1', '×2', '×3', '×4'], value: 'Auto', note: 'Odd scales make the art shimmer.' },
      { name: 'VSync', toggle: true, value: true },
      { name: 'Max FPS', options: ['60', '120', '144', 'unlimited'], value: '60' }
    ],
    audio: [
      { name: 'Master', slider: true, value: 80 }, { name: 'Effects', slider: true, value: 70 }, { name: 'Interface', slider: true, value: 50 },
      { name: 'Music', slider: true, value: 80 }, { name: 'Ambience', slider: true, value: 70 }, { name: 'Mute in background', toggle: true, value: true }
    ],
    interface: [
      { name: 'Tooltip delay', options: ['0.20 s', '0.40 s', '0.80 s'], value: '0.40 s' },
      { name: 'Show tips', toggle: true, value: true, extra: 'Reset tips' },
      { name: 'Cursor hints', toggle: true, value: true }, { name: 'Path preview', toggle: true, value: true },
      { name: 'Threat preview', toggle: true, value: true },
      { name: 'Enemy HP bars', options: ['damaged', 'always'], value: 'damaged', note: 'bosses and structures always' },
      { name: 'Creature plates', options: ['On', 'Threats only', 'Off'], value: 'On' },
      { name: 'Quest tracker', toggle: true, value: true, isNew: true },
      { name: 'Rarity pips', toggle: true, value: false },
      { name: 'Keep the hero visible beside windows', toggle: true, value: true },
      { name: 'Interface motion', options: ['Off', 'Calm', 'Full'], value: 'Full' },
      { name: 'Screen shake', options: ['Off', 'Gentle', 'Full'], value: 'Full' },
      { name: 'Particles', options: ['Off', 'Reduced', 'Full'], value: 'Full' },
      { name: 'Blood', options: ['Off', 'Light', 'Full'], value: 'Full' },
      { name: 'Reduce flashing', toggle: true, value: false }
    ],
    gameplay: [
      { name: 'Animation speed', options: ['Normal 1.0', 'Fast 1.5', 'Instant'], value: 'Normal 1.0' },
      { name: 'Hit pause', toggle: true, value: true }, { name: 'Damage numbers', toggle: true, value: true },
      { name: 'Show grid', toggle: true, value: false }, { name: 'Stop walking when an enemy appears', toggle: true, value: true },
      { name: 'Stop for discoveries', toggle: true, value: true }, { name: 'Travel needs a second click', toggle: true, value: false },
      { name: 'Auto-pickup', options: ['All', 'Skip Common gear', 'Off'], value: 'All' },
      { name: 'Confirm long rests', toggle: true, value: true, isNew: true },
      { name: 'Confirm dropping Rare+ items', toggle: true, value: true }, { name: 'Quick cast', toggle: true, value: true }
    ],
    controls: { note: 'every action, up to 3 keys, conflict check per context, Reset; presets Default / Vi keys (§4.7)', presets: ['Default', 'Vi keys'] },
    droppedKeys: ['interface/light', 'gameplay/confirm_descend']
  };

  /* ------------------------------------------------------------------ the sidebar's command buttons (§15.2 H17) */
  D.commands = [
    { label: 'BAG', key: 'I', name: 'Bag' }, { label: 'STATS', key: 'C', name: 'Stats' }, { label: 'SKILL', key: 'S', name: 'Skills' },
    { label: 'QUEST', key: 'L', name: 'Quest Log' }, { label: 'MAP', key: 'M', name: 'World Map' }, { label: 'MENU', key: 'ESC', name: 'Menu' }
  ];
  // DD's main menu (§2 S2)
  D.mainMenu = { buttons: ['Play', 'Settings', 'Help', 'Quit'], title: 'BOSS EXTERMINATION', lastHunted: 'glacius' };
})();
