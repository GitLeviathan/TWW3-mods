(() => {
  'use strict';

  const signedNumber = /[+−]\d+(?:[,.]\d+)?/g;
  const formatNumber = new Intl.NumberFormat('ru-RU', {maximumFractionDigits: 1});

  function currentEffect(bonus, caught, total) {
    if (!bonus.approved || caught === 0) return '';
    if (caught === 1) return bonus.first;
    if (caught === total && !bonus.per_lord) return bonus.last;
    let index = 0;
    return bonus.first.replace(signedNumber, () => {
      const first = bonus.starts[index];
      const result = bonus.per_lord ? first * caught : first + (bonus.ends[index] - first) * (caught - 1) / (total - 1);
      index++;
      return (result < 0 ? '−' : '+') + formatNumber.format(Math.abs(result));
    });
  }

  window.createPrisonBonusPanel = function ({catalog, bonuses, $, esc, render}) {
    const groups = new Map();
    for (const lord of catalog) {
      const group = groups.get(lord.race) ?? [];
      group.push(lord);
      groups.set(lord.race, group);
    }

    const ordered = [...groups.keys()].sort((a, b) => bonuses[a].name.localeCompare(bonuses[b].name, 'ru'));
    const bretonnia = 'wh_main_sc_brt_bretonnia';
    let panelOpen = false;
    let inPrisonBonuses = false;
    let activeOnly = false;
    let selectedRace = null;

    function collection(race, state) {
      const lords = groups.get(race);
      const caught = lords.filter(lord => state.captured.has(lord.key)).length;
      const definition = bonuses[race];
      return {
        ...definition, race, caught, total: lords.length,
        last: definition.per_lord ? currentEffect(definition, lords.length, lords.length) : definition.last,
        effect: currentEffect(definition, caught, lords.length),
        complete: caught === lords.length,
      };
    }

    function rewardDetails(item) {
      const remaining = item.total - item.caught;
      const status = item.complete ? 'Коллекция собрана' : `Осталось поймать: ${remaining}`;
      return `<div class="collection-reward${item.complete && item.approved ? ' earned' : ''}">
        <h4>Награда за полный набор</h4>
        <p>${esc(item.reward)}</p><span>${status}</span>
      </div>`;
    }

    function draw(state) {
      const entries = ordered.map(race => collection(race, state));
      const active = entries.filter(item => item.effect);
      $('campaign-bonus-count').textContent = active.length;
      $('campaign-bonus-trigger').setAttribute('aria-expanded', String(panelOpen));
      $('campaign-bonus-popup').hidden = !panelOpen;
      $('campaign-bonus-list').innerHTML = active.length
        ? active.map(item => `<li><strong>${esc(item.name)}</strong><span>${esc(item.effect)}</span>${item.complete ? `<span class="hud-earned">${esc(item.reward)}</span>` : ''}</li>`).join('')
        : '<li>Согласованные эффекты появятся после перевода первого подходящего лорда в постоянную камеру.</li>';

      $('prison-bonuses').hidden = !inPrisonBonuses;
      $('prison-roster').hidden = inPrisonBonuses;
      $('prison-bonus-tab').setAttribute('aria-pressed', String(inPrisonBonuses));
      if (!inPrisonBonuses) return;

      $('bonus-active-filter').checked = activeOnly;
      const visible = activeOnly ? active : [...active, ...entries.filter(item => !item.effect)];
      const selected = visible.find(item => item.race === selectedRace) ?? visible[0];
      selectedRace = selected?.race ?? null;
      const raceList = $('bonus-races');
      const scrollTop = raceList.scrollTop;
      raceList.innerHTML = visible.map(item => `<li><button type="button" class="bonus-race" data-bonus-race="${esc(item.race)}" aria-pressed="${item === selected}">
        <span>${esc(item.name)}${!item.approved ? '<small>Проект</small>' : ''}</span>
        <span class="bonus-race-count${item.effect ? ' bonus-race-active' : ''}">${item.caught} / ${item.total}</span>
      </button></li>`).join('');
      raceList.scrollTop = scrollTop;

      $('bonus-reading').innerHTML = selected ? `<header class="bonus-race-heading">
        <div><h3>${esc(selected.name)}</h3><span>${selected.approved ? 'Бонусы фракции Иврессе' : 'Проект бонусов'}</span></div>
        <strong aria-label="В постоянных камерах ${selected.caught} из ${selected.total}">${selected.caught} / ${selected.total}</strong>
      </header>
      <div class="bonus-current"><h4>Действует сейчас</h4><p>${selected.effect ? esc(selected.effect) : selected.approved ? 'Переведите лорда этой расы в постоянную камеру.' : 'Эффекты строки ещё обсуждаются.'}</p></div>
      <dl class="bonus-thresholds"><div><dt>За первого лорда</dt><dd>${esc(selected.first)}</dd></div>
      <div><dt>За всех лордов, суммарно</dt><dd>${esc(selected.last)}</dd></div></dl>
      ${rewardDetails(selected)}` : '<p class="bonus-no-active">Действующих бонусов пока нет. Снимите фильтр, чтобы посмотреть награды всех рас.</p>';
    }

    function open(race = null) {
      if (race) {
        selectedRace = race;
        activeOnly = false;
      }
      panelOpen = false;
      inPrisonBonuses = true;
      render();
      $('prison-bonus-title').focus();
    }

    function closePopup(restoreFocus = false) {
      if (!panelOpen) return;
      panelOpen = false;
      $('campaign-bonus-trigger').setAttribute('aria-expanded', 'false');
      $('campaign-bonus-popup').hidden = true;
      if (restoreFocus) $('campaign-bonus-trigger').focus();
    }

    function handleClick(button, state) {
      if (button.dataset.bonusRace) {
        selectedRace = button.dataset.bonusRace;
        draw(state);
        $('bonus-races').querySelector('[aria-pressed="true"]')?.focus();
      } else if (button.dataset.showRaceBonus) {
        open(button.dataset.showRaceBonus);
      } else if (button.id === 'campaign-bonus-trigger') {
        panelOpen = !panelOpen;
        draw(state);
      } else if (button.id === 'campaign-bonus-details' || button.id === 'prison-bonus-tab') {
        open();
      } else if (button.id === 'bonus-demo') {
        const demo = [
          ...groups.get(bretonnia),
          groups.get('wh_main_sc_dwf_dwarfs')[0],
          groups.get('wh2_main_sc_def_dark_elves')[0],
        ];
        state.captured = new Set(demo.map(lord => lord.key));
        for (const lord of demo) state.native.delete(lord.key);
        selectedRace = bretonnia;
        render();
      } else {
        return false;
      }
      return true;
    }

    $('bonus-active-filter').addEventListener('change', event => {
      activeOnly = event.target.checked;
      render();
    });

    return {
      draw, handleClick, closePopup, collection,
      isOpen: () => inPrisonBonuses,
      showRoster: () => { inPrisonBonuses = false; },
      reset: () => { panelOpen = false; inPrisonBonuses = false; activeOnly = false; selectedRace = null; },
    };
  };
})();
