import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
	static values = {
		canManage: Boolean,
	};

	connect() {
		this.selectedTask = null;
		this.draggedTask = null;
		this.moving = false;
		this.lastPointerType = null;
	}

	pointerDown(event) {
		this.lastPointerType = event.pointerType;
	}

	click(event) {
		if (!this.canManageValue) return;
		if (this.lastPointerType !== 'touch') return;

		const task = event.target.closest('.task-calendar__task');
		const day = event.target.closest('.task-calendar__day');

		if (task) {
			event.preventDefault();

			if (this.selectedTask === task) {
				this.clearSelection();
				window.location.assign(task.href);
				return;
			}

			this.selectTask(task);
			return;
		}

		if (this.selectedTask && day) {
			event.preventDefault();
			this.moveTask(this.selectedTask, day);
		}
	}

	dragStart(event) {
		if (!this.canManageValue) {
			event.preventDefault();
			return;
		}

		const task = event.target.closest('.task-calendar__task');

		if (!task) return;

		this.draggedTask = task;
		event.dataTransfer.effectAllowed = 'move';
		event.dataTransfer.setData('text/plain', task.dataset.taskId);
	}

	dragOver(event) {
		if (!this.canManageValue) return;

		const day = event.target.closest('.task-calendar__day');

		if (!day || !this.draggedTask) return;

		event.preventDefault();
		event.dataTransfer.dropEffect = 'move';

		this.clearDropTargets();
		day.classList.add('is-drop-target');
	}

	drop(event) {
		if (!this.canManageValue) return;

		const day = event.target.closest('.task-calendar__day');

		if (!day || !this.draggedTask) return;

		event.preventDefault();

		this.clearDropTargets();
		this.moveTask(this.draggedTask, day);
	}

	dragEnd() {
		this.draggedTask = null;
		this.clearDropTargets();
	}

	selectTask(task) {
		if (!this.canManageValue) return;

		this.clearSelection();

		this.selectedTask = task;
		task.classList.add('is-selected');

		this.announce('移動先の日付を選択してください。');
	}

	async moveTask(task, day) {
		if (!this.canManageValue) return;
		if (this.moving || !task || !day) return;

		const dueDate = day.dataset.date;
		const currentDay = task.closest('.task-calendar__day');

		if (!dueDate || currentDay === day) {
			this.clearSelection();
			return;
		}

		this.moving = true;
		task.classList.add('is-updating');

		try {
			const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content;

			const response = await fetch(task.dataset.updateUrl, {
				method: 'PATCH',
				credentials: 'same-origin',
				headers: {
					'Content-Type': 'application/x-www-form-urlencoded',
					Accept: 'application/json',
					'X-CSRF-Token': csrfToken,
				},
				body: new URLSearchParams({
					due_date: dueDate,
				}),
			});

			if (!response.ok) {
				throw new Error('期限の更新に失敗しました。');
			}

			const result = await response.json();

			if (!result.due_date) {
				throw new Error('更新後の期限を取得できませんでした。');
			}

			const taskList = day.querySelector('.task-calendar__day-tasks');

			if (!taskList) {
				throw new Error('移動先の日付が見つかりません。');
			}

			taskList.appendChild(task);
			this.announce('期限を変更しました。');
		} catch (error) {
			this.announce(error.message || '期限の変更に失敗しました。');
		} finally {
			task.classList.remove('is-updating');
			this.moving = false;
			this.clearSelection();
			this.clearDropTargets();
		}
	}

	clearSelection() {
		if (this.selectedTask) {
			this.selectedTask.classList.remove('is-selected');
		}

		this.selectedTask = null;
	}

	clearDropTargets() {
		this.element
			.querySelectorAll('.task-calendar__day.is-drop-target')
			.forEach((day) => day.classList.remove('is-drop-target'));
	}

	announce(message) {
		const status = this.element.querySelector('[data-calendar-status]');

		if (status) {
			status.textContent = message;
		}
	}
}
