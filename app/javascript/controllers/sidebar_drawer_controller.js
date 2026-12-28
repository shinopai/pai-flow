import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
	static targets = ['checkbox', 'header'];

	static values = {
		offset: { type: Number, default: 0 },
	};

	connect() {
		this.updateTop = this.updateTop.bind(this);
		this.handleKeydown = this.handleKeydown.bind(this);
		this.closeDrawer = this.closeDrawer.bind(this);

		this.updateTop();

		window.addEventListener('scroll', this.updateTop, { passive: true });
		window.addEventListener('resize', this.updateTop, { passive: true });
		document.addEventListener('keydown', this.handleKeydown);
		document.addEventListener('turbo:before-cache', this.closeDrawer);
	}

	disconnect() {
		window.removeEventListener('scroll', this.updateTop);
		window.removeEventListener('resize', this.updateTop);
		document.removeEventListener('keydown', this.handleKeydown);
		document.removeEventListener('turbo:before-cache', this.closeDrawer);
	}

	updateTop() {
		const header = this.hasHeaderTarget ? this.headerTarget : document.querySelector('header');

		if (!header) {
			this.element.style.setProperty('--drawer-top', '0px');
			return;
		}

		const headerHeight = header.offsetHeight || 104;
		const remainingHeader = Math.max(headerHeight - window.scrollY, 0);
		const topPx = remainingHeader > 0 ? remainingHeader + this.offsetValue : 0;

		this.element.style.setProperty('--drawer-top', `${topPx}px`);
	}

	handleKeydown(event) {
		if (event.key !== 'Escape') return;

		this.closeDrawer();
	}

	closeDrawer() {
		if (!this.hasCheckboxTarget) return;

		this.checkboxTarget.checked = false;
	}
}
