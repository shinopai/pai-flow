import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
	static values = {
		reorderUrl: String,
		canManage: Boolean,
	};

	connect() {
		this.draggedCard = null;
		this.origin = null;
		this.pointerId = null;

		this.pointerMove = this.pointerMove.bind(this);
		this.pointerUp = this.pointerUp.bind(this);
		this.pointerCancel = this.pointerCancel.bind(this);
	}

	disconnect() {
		this.removePointerListeners();
	}

	start(event) {
		if (!this.canManageValue || event.button !== 0) return;

		const handle = event.target.closest('[data-task-kanban-handle]');
		if (!handle) return;

		const card = handle.closest('.task-kanban__card');
		if (!card) return;

		event.preventDefault();

		this.draggedCard = card;
		this.pointerId = event.pointerId;

		this.origin = {
			parent: card.parentElement,
			nextSibling: card.nextSibling,
			status: card.dataset.taskStatus,
			column: card.closest('.task-kanban__column'),
		};

		card.style.opacity = '0.45';
		card.style.pointerEvents = 'none';

		document.addEventListener('pointermove', this.pointerMove);
		document.addEventListener('pointerup', this.pointerUp);
		document.addEventListener('pointercancel', this.pointerCancel);
	}

	pointerMove(event) {
		if (!this.draggedCard || event.pointerId !== this.pointerId) return;

		const target = document.elementFromPoint(event.clientX, event.clientY);

		const column = target?.closest('.task-kanban__column');
		if (!column) {
			this.clearDropTargets();
			return;
		}

		const cards = column.querySelector('.task-kanban__cards');
		const targetCard = target.closest('.task-kanban__card');

		this.clearDropTargets();
		column.style.outline = '2px solid currentColor';

		if (!targetCard || targetCard === this.draggedCard) {
			cards.appendChild(this.draggedCard);
			return;
		}

		const rect = targetCard.getBoundingClientRect();
		const insertBefore = event.clientY < rect.top + rect.height / 2;

		cards.insertBefore(this.draggedCard, insertBefore ? targetCard : targetCard.nextSibling);
	}

	async pointerUp(event) {
		if (!this.draggedCard || event.pointerId !== this.pointerId) return;

		const card = this.draggedCard;
		this.removePointerListeners();

		const targetColumn = card.closest('.task-kanban__column');

		try {
			if (!targetColumn) {
				this.restoreCard();
				return;
			}

			const targetStatus = targetColumn.dataset.status;

			if (targetStatus === this.origin.status) {
				await this.persistOrder(card, targetColumn);
				this.announce('タスクの並び順を保存しました。');
			} else {
				await this.persistStatus(card, targetStatus);
				card.dataset.taskStatus = targetStatus;
				this.placeByPosition(card, targetColumn);
				this.announce('タスクのステータスを変更しました。');
			}

			this.updateColumnState(this.origin.column);
			this.updateColumnState(targetColumn);
		} catch (error) {
			this.restoreCard();
			this.announce(error.message || 'タスクの移動に失敗しました。');
		} finally {
			card.style.opacity = '';
			card.style.pointerEvents = '';

			this.draggedCard = null;
			this.origin = null;
			this.pointerId = null;

			this.clearDropTargets();
		}
	}

	pointerCancel(event) {
		if (!this.draggedCard || event.pointerId !== this.pointerId) return;

		this.removePointerListeners();
		this.restoreCard();

		this.draggedCard.style.opacity = '';
		this.draggedCard.style.pointerEvents = '';

		this.draggedCard = null;
		this.origin = null;
		this.pointerId = null;

		this.clearDropTargets();
	}

	async persistOrder(card, column) {
		const parentTaskId = card.dataset.parentTaskId || '';

		const scopeCards = [...this.element.querySelectorAll('.task-kanban__card')]
			.filter((item) => (item.dataset.parentTaskId || '') === parentTaskId)
			.sort((a, b) => Number(a.dataset.taskPosition) - Number(b.dataset.taskPosition));

		const statusCards = [...column.querySelectorAll('.task-kanban__card')].filter(
			(item) => (item.dataset.parentTaskId || '') === parentTaskId,
		);

		const statusIndexes = [];

		scopeCards.forEach((item, index) => {
			if (item.dataset.taskStatus === card.dataset.taskStatus) {
				statusIndexes.push(index);
			}
		});

		if (statusIndexes.length !== statusCards.length) {
			throw new Error('並び替え対象を正しく取得できませんでした。');
		}

		const orderedCards = [...scopeCards];

		statusIndexes.forEach((index, order) => {
			orderedCards[index] = statusCards[order];
		});

		const taskIds = orderedCards.map((item) => item.dataset.taskId);

		const originalIds = scopeCards.map((item) => item.dataset.taskId);

		if (taskIds.every((id, index) => id === originalIds[index])) {
			return;
		}

		const response = await fetch(this.reorderUrlValue, {
			method: 'PATCH',
			credentials: 'same-origin',
			headers: this.requestHeaders(),
			body: JSON.stringify({
				task_ids: taskIds,
				parent_task_id: parentTaskId || null,
			}),
		});

		if (!response.ok) {
			throw new Error('並び順の保存に失敗しました。');
		}

		orderedCards.forEach((item, index) => {
			item.dataset.taskPosition = index;
		});
	}

	async persistStatus(card, status) {
		const response = await fetch(card.dataset.updateUrl, {
			method: 'PATCH',
			credentials: 'same-origin',
			headers: this.requestHeaders(),
			body: JSON.stringify({
				task: {
					status: status,
				},
			}),
		});

		if (!response.ok) {
			throw new Error('ステータスの変更に失敗しました。');
		}
	}

	placeByPosition(card, column) {
		const parentTaskId = card.dataset.parentTaskId || '';
		const position = Number(card.dataset.taskPosition);

		const peers = [...column.querySelectorAll('.task-kanban__card')].filter(
			(item) => item !== card && (item.dataset.parentTaskId || '') === parentTaskId,
		);

		const nextCard = peers.find((item) => Number(item.dataset.taskPosition) > position);

		if (nextCard) {
			nextCard.before(card);
			return;
		}

		if (peers.length > 0) {
			peers[peers.length - 1].after(card);
			return;
		}

		column.querySelector('.task-kanban__cards').appendChild(card);
	}

	requestHeaders() {
		return {
			'Content-Type': 'application/json',
			Accept: 'application/json',
			'X-CSRF-Token': document.querySelector('meta[name="csrf-token"]')?.content,
		};
	}

	updateColumnState(column) {
		if (!column) return;

		const cards = column.querySelector('.task-kanban__cards');
		const count = cards.querySelectorAll('.task-kanban__card').length;

		column.querySelector('.task-kanban__count').textContent = count;

		const emptyMessage = cards.querySelector('.task-kanban__empty');

		if (count === 0 && !emptyMessage) {
			const message = document.createElement('p');
			message.className = 'task-kanban__empty';
			message.textContent = 'このステータスのタスクはありません。';
			cards.appendChild(message);
		} else if (count > 0 && emptyMessage) {
			emptyMessage.remove();
		}
	}

	restoreCard() {
		if (!this.draggedCard || !this.origin) return;

		const { parent, nextSibling } = this.origin;

		if (nextSibling && nextSibling.parentElement === parent) {
			parent.insertBefore(this.draggedCard, nextSibling);
		} else {
			parent.appendChild(this.draggedCard);
		}

		this.updateColumnState(this.origin.column);
		this.updateColumnState(this.draggedCard.closest('.task-kanban__column'));
	}

	clearDropTargets() {
		this.element.querySelectorAll('.task-kanban__column').forEach((column) => {
			column.style.outline = '';
		});
	}

	removePointerListeners() {
		document.removeEventListener('pointermove', this.pointerMove);
		document.removeEventListener('pointerup', this.pointerUp);
		document.removeEventListener('pointercancel', this.pointerCancel);
	}

	announce(message) {
		const status = this.element.querySelector('[data-kanban-status]');

		if (status) {
			status.textContent = message;
		}
	}
}
