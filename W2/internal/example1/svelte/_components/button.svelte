<script>
	import { api } from '../api-client.js';

	let { title = '' } = $props();

	// since _components starts with underscore, should not generate .html automatically

	async function hitApi() {
		try {
			const data = await api.Health();
			alert(JSON.stringify(data, null, 2));
		} catch (error) {
			alert(`API request failed: ${error.message}`);
		}
	}
</script>

<button onclick={hitApi}>{title}</button>
