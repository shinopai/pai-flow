import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
	static targets = ['button'];

	static values = {
		preferencesUrl: String,
	};

	connect() {
		this.switching = false;

		const activeButton = this.buttonTargets.find(
			(button) => button.getAttribute('aria-pressed') === 'true',
		);

		const frame = document.getElementById('task_view');

		if (!activeButton || !frame) return;

		const selectedUrl = activeButton.dataset.taskViewUrlParam;
		const selectedPath = new URL(selectedUrl, window.location.origin).pathname;

		if (selectedPath !== window.location.pathname) {
			frame.src = selectedUrl;
		}
	}

	async switch(event) {
		event.preventDefault();

		if (this.switching) return;

		const { name, url } = event.params;
		const frame = document.getElementById('task_view');

		if (!frame || !name || !url) return;

		if (event.currentTarget.getAttribute('aria-pressed') === 'true') {
			return;
		}

		this.switching = true;

		try {
			const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content;

			const response = await fetch(this.preferencesUrlValue, {
				method: 'PATCH',
				headers: {
					'Content-Type': 'application/json',
					Accept: 'application/json',
					'X-CSRF-Token': csrfToken,
				},
				body: JSON.stringify({
					task_display_preferences: {
						last_selected_task_view: name,
					},
				}),
			});

			if (!response.ok) {
				throw new Error(`表示設定の保存に失敗しました (${response.status})`);
			}

			this.buttonTargets.forEach((button) => {
				const isActive = button.dataset.taskViewNameParam === name;

				button.setAttribute('aria-pressed', String(isActive));
			});

			frame.src = url;
		} catch (error) {
			console.error(error);
			window.alert('表示形式を保存できませんでした。もう一度お試しください。');
		} finally {
			this.switching = false;
		}
	}
}
