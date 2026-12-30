import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
	static values = {
		canManage: Boolean,
		previousMonthUrl: String,
		nextMonthUrl: String,
	};

	connect() {
		this.selectedTask = null;
		this.draggedTask = null;
		this.moving = false;
		this.lastPointerType = null;

		this.mobileQuery = window.matchMedia('(max-width: 576px)');
		this.handleViewportChange = this.handleViewportChange.bind(this);

		this.mobileQuery.addEventListener('change', this.handleViewportChange);

		this.dayElements = Array.from(this.element.querySelectorAll('.task-calendar__day'));

		this.weekStarts = this.buildWeekStarts();

		this.originalMonthTitle = this.element.querySelector(
			'.task-calendar__month-title',
		)?.dataset.calendarMonthTitle;

		this.handleViewportChange();
	}

	disconnect() {
		this.mobileQuery?.removeEventListener('change', this.handleViewportChange);
	}

	handleViewportChange() {
		if (this.mobileQuery.matches) {
			this.showWeek();
		} else {
			this.showMonth();
		}

		this.updateNavigationVisibility();
	}

	buildWeekStarts() {
		const weekStarts = new Map();

		this.dayElements.forEach((day) => {
			const date = this.parseDate(day.dataset.date);
			const weekStart = this.getWeekStart(date);
			const key = this.formatDate(weekStart);

			if (!weekStarts.has(key)) {
				weekStarts.set(key, weekStart);
			}
		});

		return Array.from(weekStarts.values());
	}

	showWeek() {
		const requestedWeek = new URLSearchParams(window.location.search).get('week');

		let targetDate = requestedWeek ? this.parseDate(requestedWeek) : new Date();

		let targetWeek = this.getWeekStart(targetDate);

		if (!this.weekStarts.some((week) => this.formatDate(week) === this.formatDate(targetWeek))) {
			targetWeek = this.weekStarts[0];
		}

		this.currentWeekIndex = this.weekStarts.findIndex(
			(week) => this.formatDate(week) === this.formatDate(targetWeek),
		);

		this.applyWeek();
	}

	showMonth() {
		this.dayElements.forEach((day) => {
			day.hidden = false;
		});

		const monthTitle = this.element.querySelector('.task-calendar__month-title');

		if (monthTitle && this.originalMonthTitle) {
			monthTitle.textContent = this.originalMonthTitle;
		}

		this.updateEmptyState();
	}

	updateNavigationVisibility() {
		const isMobile = this.mobileQuery.matches;

		this.element.querySelectorAll('[data-calendar-month-navigation]').forEach((element) => {
			element.hidden = isMobile;
		});

		this.element.querySelectorAll('[data-calendar-week-navigation]').forEach((element) => {
			element.hidden = !isMobile;
		});
	}

	updateEmptyState() {
		const emptyState = this.element.querySelector('[data-calendar-empty]');

		if (!emptyState) return;

		const isMobile = this.mobileQuery.matches;

		const visibleDays = this.dayElements.filter((day) => {
			if (day.hidden) return false;

			if (!isMobile && day.classList.contains('is-outside-month')) {
				return false;
			}

			return true;
		});

		const taskCount = visibleDays.reduce((total, day) => {
			return total + day.querySelectorAll('.task-calendar__task').length;
		}, 0);

		emptyState.textContent = isMobile
			? 'この週に期限が設定されたタスクはありません。'
			: 'この月に期限が設定されたタスクはありません。';

		emptyState.hidden = taskCount > 0;
	}

	previousWeek() {
		this.changeWeek(-1);
	}

	nextWeek() {
		this.changeWeek(1);
	}

	changeWeek(direction) {
		if (!this.mobileQuery.matches) return;

		const nextIndex = this.currentWeekIndex + direction;

		if (nextIndex >= 0 && nextIndex < this.weekStarts.length) {
			this.currentWeekIndex = nextIndex;
			this.applyWeek();
			return;
		}

		this.navigateToAdjacentMonth(direction);
	}

	navigateToAdjacentMonth(direction) {
		const targetWeek = new Date(this.weekStarts[this.currentWeekIndex]);

		targetWeek.setDate(targetWeek.getDate() + direction * 7);

		const targetUrl = direction < 0 ? this.previousMonthUrlValue : this.nextMonthUrlValue;

		const url = new URL(targetUrl, window.location.origin);

		url.searchParams.set('week', this.formatDate(targetWeek));

		window.location.assign(url.toString());
	}

	applyWeek() {
		const weekStart = this.weekStarts[this.currentWeekIndex];

		if (!weekStart) return;

		const weekEnd = new Date(weekStart);
		weekEnd.setDate(weekEnd.getDate() + 6);

		const weekStartKey = this.formatDate(weekStart);
		const weekEndKey = this.formatDate(weekEnd);

		this.dayElements.forEach((day) => {
			const date = day.dataset.date;

			day.hidden = date < weekStartKey || date > weekEndKey;
		});

		const monthTitle = this.element.querySelector('.task-calendar__month-title');

		if (monthTitle) {
			monthTitle.textContent = this.formatWeekLabel(weekStart, weekEnd);
		}

		this.updateEmptyState();
	}

	formatWeekLabel(start, end) {
		const startMonth = start.getMonth() + 1;
		const endMonth = end.getMonth() + 1;

		if (startMonth === endMonth) {
			return `${startMonth}月${start.getDate()}日〜${end.getDate()}日`;
		}

		return `${startMonth}月${start.getDate()}日〜${endMonth}月${end.getDate()}日`;
	}

	getWeekStart(date) {
		const result = new Date(date);
		result.setDate(result.getDate() - result.getDay());

		return result;
	}

	parseDate(value) {
		const [year, month, day] = value.split('-').map(Number);

		return new Date(year, month - 1, day);
	}

	formatDate(date) {
		const year = date.getFullYear();
		const month = String(date.getMonth() + 1).padStart(2, '0');
		const day = String(date.getDate()).padStart(2, '0');

		return `${year}-${month}-${day}`;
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
			this.updateEmptyState();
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
