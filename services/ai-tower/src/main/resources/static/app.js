'use strict';
// All server text is inserted with textContent only: titles and summaries are untrusted.
let token = sessionStorage.getItem('tower-token');
const $ = (id) => document.getElementById(id);

async function api(method, path, body) {
  const response = await fetch('/api/v1/control' + path, {
    method,
    headers: { Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await response.text();
  if (!response.ok) throw new Error(response.status + ' ' + text);
  return text ? JSON.parse(text) : null;
}

function el(tag, text, className) {
  const node = document.createElement(tag);
  if (text !== undefined) node.textContent = text;
  if (className) node.className = className;
  return node;
}

function button(label, action) {
  const node = el('button', label);
  node.type = 'button';
  node.addEventListener('click', () => run(action));
  return node;
}

// The result shown is always what the server says after the operation.
async function run(action) {
  $('error').textContent = '';
  try {
    await action();
    await refresh();
  } catch (error) {
    $('error').textContent = error.message;
  }
}

function fill(id, items, render, empty) {
  $(id).replaceChildren(...(items.length ? items.map(render) : [el('li', empty)]));
}

function cards(overview) {
  const links = overview.agentsByLink;
  const tasks = overview.tasksByStatus;
  const values = [
    ['Агентов в реестре', overview.registeredAgents], ['Управляемых', links.MANAGED || 0],
    ['Только ручная передача', links.MANUAL_HANDOFF || 0], ['Не подключено', links.NOT_CONNECTED || 0],
    ['В работе', tasks.IN_PROGRESS || 0], ['Заблокировано', tasks.BLOCKED || 0],
    ['Открытые PR', overview.openPullRequests], ['main', overview.mainCi],
    ['Вопросы', overview.openDecisions], ['Согласования', overview.pendingApprovals],
    ['Оценка расхода, $ (не списание)', overview.reportedRunCostUsd],
  ];
  $('cards').replaceChildren(...values.map(([label, value]) => {
    const card = el('div', label, 'card');
    card.append(el('b', String(value)));
    return card;
  }));
}

function tower(agents) {
  const floors = [];
  for (let floor = 8; floor >= 1; floor--) {
    const here = agents.filter((a) => a.agent.floor === floor);
    const row = el('div', undefined, 'floor');
    row.append(el('strong', floor + ' · ' + (here[0]?.agent.department || (floor === 3 ? 'Finance and Operations' : 'Partners and Support'))));
    if (!here.length) row.append(el('span', floor === 3 ? 'Согласования и бюджет — ниже' : 'Будущий отдел', 'hint'));
    for (const { agent, state } of here) {
      const node = button(agent.id.replace('ZANGAR-', ''), async () => {
        alert([agent.id, agent.role, 'Связь: ' + state.link, 'Статус: ' + state.status,
          'Источник: ' + state.source, 'Время: ' + (state.at || '—')].join('\n'));
      });
      node.className = 'agent ' + state.status;
      node.title = state.link + ' · ' + state.status;
      row.append(node);
    }
    floors.push(row);
  }
  $('tower').replaceChildren(...floors);
  if ($('assignee').options.length === 0) {
    $('assignee').append(new Option('Без исполнителя', ''), ...agents.map((a) => new Option(a.agent.id, a.agent.id)));
  }
}

function approvalRow(approval) {
  const row = el('li', `${approval.operation} · задача ${approval.taskId} · ${approval.status} `);
  if (approval.status === 'PENDING') {
    row.append(
      button('Согласовать на 24 ч', async () => {
        const { task } = await api('GET', '/tasks/' + approval.taskId);
        if (confirm([approval.operation, task.assigneeId, task.title, task.description].join('\n'))) {
          await api('POST', '/approvals/' + approval.id, { approve: true });
        }
      }),
      button('Отклонить', () => api('POST', '/approvals/' + approval.id, { approve: false })));
  }
  return row;
}

function decisionRow(decision) {
  const row = el('li', `[${decision.category} → ${decision.responsible}] ${decision.question} ${decision.answer ? '— ' + decision.answer : ''} `);
  if (!decision.answer) {
    row.append(button('Ответить', async () => {
      const answer = prompt(decision.question + '\n' + decision.options.join(' / '));
      if (answer) await api('POST', `/decisions/${decision.id}/answer`, { answer });
    }));
  }
  return row;
}

function taskRow(task) {
  const row = el('li', `#${task.seq} [${task.status}] ${task.title} · ${task.assigneeId || 'без исполнителя'} ${task.blocker || ''} `);
  row.append(button('Результат', async () => {
    const details = await api('GET', '/tasks/' + task.id);
    const last = details.runs.at(-1);
    alert(last ? [last.state, last.summary || '', ...last.evidence].join('\n') : 'Запусков нет');
  }));
  if (task.status === 'IN_REVIEW') {
    row.append(
      button('Принять', () => api('POST', `/tasks/${task.id}/review`, { approve: true })),
      button('Вернуть', async () => {
        const note = prompt('Что исправить?');
        if (note) await api('POST', `/tasks/${task.id}/review`, { approve: false, note });
      }));
  }
  if (!['DONE', 'CANCELLED'].includes(task.status)) {
    row.append(button('Остановить', () => api('POST', `/tasks/${task.id}/cancel`)));
  }
  return row;
}

async function refresh() {
  const [overview, agents, tasks, approvals, decisions, observations] = await Promise.all(
    ['/overview', '/agents', '/tasks', '/approvals', '/decisions', '/observations'].map((path) => api('GET', path)));
  cards(overview);
  tower(agents);
  fill('tasks', tasks, taskRow, 'Задач нет');
  fill('approvals', approvals, approvalRow, 'Нет запросов');
  fill('decisions', decisions, decisionRow, 'Нет вопросов');
  fill('observations', observations, (o) => el('li', `${o.kind} ${o.ref} · ${o.subject} · ${o.state} · ${o.observedAt} · ${o.summary}`), 'NOT CONNECTED');
  $('stop').hidden = false;
  $('stop').textContent = overview.emergencyStop ? 'Снять Emergency Stop' : 'Emergency Stop';
  $('stop').onclick = () => run(() => api('POST', '/emergency-stop', { on: !overview.emergencyStop, reason: 'dashboard' }));
  $('updated').textContent = 'Обновлено ' + new Date().toLocaleTimeString();
  $('login').hidden = true;
  $('app').hidden = false;
}

$('login').addEventListener('submit', async (event) => {
  event.preventDefault();
  token = $('token').value;
  $('token').value = '';
  try {
    await refresh();
    sessionStorage.setItem('tower-token', token);
  } catch (error) {
    $('updated').textContent = error.message;
  }
});

$('create').addEventListener('submit', (event) => {
  event.preventDefault();
  run(async () => {
    await api('POST', '/tasks', {
      type: 'TASK', title: $('title').value, description: $('description').value, acceptance: $('acceptance').value,
      assigneeId: $('assignee').value || null, priority: Number($('priority').value),
    });
    event.target.reset();
  });
});

const poll = () => token && refresh().catch(() => { $('updated').textContent = 'STALE'; });
poll();
setInterval(poll, 10000);
