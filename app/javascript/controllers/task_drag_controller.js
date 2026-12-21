import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
	static values = {
		reorderUrl: String,
		enabled: Boolean,
	};

	connect() {
		this.draggedItem = null;
		this.draggedList = null;
		this.originalOrder = null;

		this.element.addEventListener('pointerdown', this.handlePointerDown);

		this.element.addEventListener('turbo:frame-load', this.handleFrameLoad);

		this.addDragHandles();
	}

	disconnect() {
		this.element.removeEventListener('pointerdown', this.handlePointerDown);

		this.element.removeEventListener('turbo:frame-load', this.handleFrameLoad);

		this.removeDocumentListeners();
	}

	handlePointerDown = (event) => {
		if (!this.enabledValue) return;

		const handle = event.target.closest('[data-task-drag-handle]');
		if (!handle) return;

		const item = handle.closest('[data-task-drag-item]');
		const list = item?.parentElement;

		if (!item || !list?.matches('[data-task-drag-list]')) return;

		event.preventDefault();

		this.draggedItem = item;
		this.draggedList = list;
		this.originalOrder = this.getItemIds(list);

		this.draggedItem.classList.add('is-dragging');

		this.pointerId = event.pointerId;

		document.addEventListener('pointermove', this.handlePointerMove);
		document.addEventListener('pointerup', this.handlePointerUp);
		document.addEventListener('pointercancel', this.handlePointerCancel);
	};

	handlePointerMove = (event) => {
		if (!this.draggedItem || event.pointerId !== this.pointerId) return;

		event.preventDefault();

		const target = document
			.elementFromPoint(event.clientX, event.clientY)
			?.closest('[data-task-drag-item]');

		if (!target || target === this.draggedItem) return;
		if (target.parentElement !== this.draggedList) return;

		const rect = target.getBoundingClientRect();
		const insertAfter = event.clientY > rect.top + rect.height / 2;

		if (insertAfter) {
			this.draggedList.insertBefore(this.draggedItem, target.nextElementSibling);
		} else {
			this.draggedList.insertBefore(this.draggedItem, target);
		}
	};

	handlePointerUp = async (event) => {
		if (!this.draggedItem || event.pointerId !== this.pointerId) return;

		const list = this.draggedList;
		const originalOrder = this.originalOrder;
		const newOrder = this.getItemIds(list);

		this.finishDragging();

		if (JSON.stringify(originalOrder) === JSON.stringify(newOrder)) return;

		try {
			await this.saveOrder(list, newOrder);
		} catch (error) {
			console.error('タスクの並び替えに失敗しました。', error);
			window.location.reload();
		}
	};

	handlePointerCancel = (event) => {
		if (!this.draggedItem || event.pointerId !== this.pointerId) return;

		this.restoreOriginalOrder();
		this.finishDragging();
	};

	handleFrameLoad = () => {
		this.addDragHandles();
	};

	addDragHandles() {
		if (!this.enabledValue) return;

		this.element.querySelectorAll('[data-task-drag-item]').forEach((item) => {
			if (item.querySelector('[data-task-drag-handle]')) return;

			const handle = document.createElement('button');

			handle.type = 'button';
			handle.className = 'task-list__drag-handle';
			handle.dataset.taskDragHandle = '';
			handle.setAttribute('aria-label', 'ドラッグして並び替え');
			handle.textContent = '⠿';

			item.insertBefore(handle, item.firstChild);
		});
	}

	getItemIds(list) {
		return Array.from(list.children)
			.filter((item) => item.matches('[data-task-drag-item]'))
			.map((item) => item.dataset.taskId);
	}

	async saveOrder(list, taskIds) {
		const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content;

		const parentTaskId = list.dataset.parentTaskId;

		const body = { task_ids: taskIds };

		if (parentTaskId) {
			body.parent_task_id = parentTaskId;
		}

		const response = await fetch(this.reorderUrlValue, {
			method: 'PATCH',
			headers: {
				'Content-Type': 'application/json',
				'X-CSRF-Token': csrfToken,
				Accept: 'application/json',
			},
			credentials: 'same-origin',
			body: JSON.stringify(body),
		});

		if (!response.ok) {
			throw new Error(`HTTP ${response.status}`);
		}
	}

	restoreOriginalOrder() {
		if (!this.draggedList || !this.originalOrder) return;

		const items = new Map(
			Array.from(this.draggedList.children)
				.filter((item) => item.matches('[data-task-drag-item]'))
				.map((item) => [item.dataset.taskId, item]),
		);

		this.originalOrder.forEach((id) => {
			const item = items.get(id);
			if (item) this.draggedList.appendChild(item);
		});
	}

	finishDragging() {
		this.draggedItem?.classList.remove('is-dragging');

		this.draggedItem = null;
		this.draggedList = null;
		this.originalOrder = null;
		this.pointerId = null;

		this.removeDocumentListeners();
	}

	removeDocumentListeners() {
		document.removeEventListener('pointermove', this.handlePointerMove);
		document.removeEventListener('pointerup', this.handlePointerUp);
		document.removeEventListener('pointercancel', this.handlePointerCancel);
	}
}
