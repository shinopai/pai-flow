import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
	static targets = ['dialog', 'message'];

	connect() {
		this.resolvePending = null;
		this.previousConfirm = window.Turbo.config.forms.confirm;

		window.Turbo.config.forms.confirm = (message) => {
			return this.open(message);
		};
	}

	disconnect() {
		if (window.Turbo?.config?.forms) {
			window.Turbo.config.forms.confirm = this.previousConfirm;
		}

		this.finish(false);
	}

	open(message) {
		if (this.resolvePending) {
			this.finish(false);
		}

		this.messageTarget.textContent = message;

		return new Promise((resolve) => {
			this.resolvePending = resolve;
			this.dialogTarget.showModal();
		});
	}

	confirm() {
		this.finish(true);
	}

	cancel() {
		this.finish(false);
	}

	handleCancel(event) {
		event.preventDefault();
		this.finish(false);
	}

	handleDialogClick(event) {
		if (event.target === this.dialogTarget) {
			this.finish(false);
		}
	}

	finish(confirmed) {
		if (!this.resolvePending) return;

		const resolve = this.resolvePending;

		this.resolvePending = null;

		if (this.dialogTarget.open) {
			this.dialogTarget.close();
		}

		resolve(confirmed);
	}
}
