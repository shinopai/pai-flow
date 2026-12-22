import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
	static targets = ['errorField'];

	connect() {
		if (!this.hasErrorFieldTarget) return;

		requestAnimationFrame(() => {
			this.element.scrollIntoView({
				behavior: 'smooth',
				block: 'center',
			});

			this.errorFieldTarget.focus({
				preventScroll: true,
			});
		});
	}
}
