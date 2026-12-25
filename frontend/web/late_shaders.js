// Godot prepares every variant of every shader as soon as a material turns up, one after
// the other, and waits for each. The game has over 200, of which it draws fewer than 90,
// and a browser new to the game took most of the loading time over them.
//
// This stands between the game and WebGL. A shader program is only prepared once something
// is drawn with it, and then in the background. Until it is ready, whatever it draws is left
// out of the picture. What the game asks about a program before that is answered from its
// source. shadersWaiting() tells the loading screen how many are still on their way.
//
// tools/export_web.sh puts this file into the page.
(() => {
	if (typeof WebGL2RenderingContext === 'undefined') return;
	const COMPILE_STATUS = 0x8B81, LINK_STATUS = 0x8B82, ACTIVE_UNIFORMS = 0x8B86;
	const COMPLETION_STATUS = 0x91B1, INVALID_INDEX = 0xFFFFFFFF;
	const UNIFORM = /^[ \t]*(?:layout\s*\([^)]*\)\s*)?uniform\s+(?:(?:lowp|mediump|highp)\s+)?\w+\s+(\w+)\s*(?:\[\s*(\w+)\s*\])?\s*(?:=[^;]*)?;/gm;
	const BLOCK = /\buniform\s+(\w+)\s*(?:\/\/[^\n]*)?\s*\{/g;
	const gl = WebGL2RenderingContext.prototype;
	// WebGL as the browser has it, called as real.name.call(context, ...).
	const real = {};
	const replace = (name, make) => {
		real[name] = gl[name];
		gl[name] = make(gl[name]);
	};
	// Programs being prepared in the background.
	const waiting = new Set();

	// What a shader's source says it takes. Null where that cannot be told.
	const read = (shader) => {
		if (shader.takes === undefined) {
			const uniforms = new Map(), blocks = new Set();
			shader.takes = { uniforms, blocks };
			for (const [, name, length] of shader.source.matchAll(UNIFORM)) {
				let size = length === undefined ? 1 : parseInt(length);
				if (Number.isNaN(size)) {
					const said = shader.source.match(new RegExp('\\b' + length + '\\s*=?\\s*(\\d+)'));
					if (!said) { shader.takes = null; return null; }
					size = parseInt(said[1]);
				}
				uniforms.set(name, Math.max(size, uniforms.get(name) || 0));
			}
			for (const [, name] of shader.source.matchAll(BLOCK)) blocks.add(name);
		}
		return shader.takes;
	};

	// Has the browser prepare a program. It goes on by itself where the browser can do that.
	const start = (context, program) => {
		const late = program.late;
		late.started = true;
		for (const shader of late.shaders) {
			if (shader.compiled) continue;
			shader.compiled = true;
			real.shaderSource.call(context, shader, shader.source);
			real.compileShader.call(context, shader);
		}
		real.linkProgram.call(context, program);
		for (const shader of late.shaders) {
			shader.waitedFor--;
			if (shader.unwanted && !shader.waitedFor) real.deleteShader.call(context, shader);
		}
	};

	// Waits for a program, and passes on what the game told it in the meantime.
	const finish = (context, program) => {
		const late = program.late;
		if (!late.started) start(context, program);
		waiting.delete(program);
		program.late = null;
		if (context.isContextLost()) return;
		if (!real.getProgramParameter.call(context, program, LINK_STATUS)) {
			console.error('A shader failed: ' + real.getProgramInfoLog.call(context, program)
				+ late.shaders.map((shader) => real.getShaderInfoLog.call(context, shader) || '').join('\n'));
		}
		for (const [name, binding] of late.bindings) {
			const index = real.getUniformBlockIndex.call(context, program, name);
			if (index !== INVALID_INDEX) real.uniformBlockBinding.call(context, program, index, binding);
		}
		real.useProgram.call(context, program);
		for (const [set, place, values] of late.values.values()) {
			real[set].call(context, find(context, place), ...values);
		}
		const inUse = context.programSet;
		real.useProgram.call(context, inUse && !inUse.late ? inUse : null);
	};

	const find = (context, place) => {
		if (place.found === undefined) place.found = real.getUniformLocation.call(context, place.program, place.name);
		return place.found;
	};

	// True if the program in use can draw now.
	const canDraw = (context) => {
		const program = context.programSet;
		if (!program || !program.late) return true;
		const late = program.late;
		if (!late.started) {
			start(context, program);
			if (context.inBackground === undefined) context.inBackground = !!context.getExtension('KHR_parallel_shader_compile');
			// Only what is drawn anew each frame may be missing from one. Others, such as the
			// sky's light, are drawn once and kept.
			if (context.inBackground && late.isScene) waiting.add(program);
		}
		if (waiting.has(program) && !real.getProgramParameter.call(context, program, COMPLETION_STATUS)) return false;
		finish(context, program);
		return true;
	};

	// Looks for itself, since what was drawn with them may be gone by the time they are ready.
	window.shadersWaiting = () => {
		for (const program of [...waiting]) {
			const context = program.late.context;
			if (context.isContextLost() || real.getProgramParameter.call(context, program, COMPLETION_STATUS)) finish(context, program);
		}
		return waiting.size;
	};

	replace('shaderSource', () => function (shader, source) { shader.source = source; });
	replace('compileShader', () => function () {});
	replace('getShaderParameter', (was) => function (shader, what) {
		return what === COMPILE_STATUS && !shader.compiled ? true : was.call(this, shader, what);
	});
	replace('getShaderInfoLog', (was) => function (shader) { return shader.compiled ? was.call(this, shader) : ''; });
	replace('deleteShader', (was) => function (shader) {
		if (shader && shader.waitedFor) shader.unwanted = true;
		else was.call(this, shader);
	});
	replace('detachShader', (was) => function (program, shader) { if (!program.late) was.call(this, program, shader); });
	replace('transformFeedbackVaryings', (was) => function (program, ...rest) {
		program.givesBack = true;
		was.call(this, program, ...rest);
	});
	replace('linkProgram', () => function (program) {
		const shaders = this.getAttachedShaders(program);
		program.late = {
			context: this, shaders, started: false, values: new Map(), bindings: new Map(), blocks: [],
			isScene: shaders.some((shader) => shader.source.includes('USE_ADDITIVE_LIGHTING')),
		};
		for (const shader of shaders) shader.waitedFor = (shader.waitedFor || 0) + 1;
		// Particles are worked out by these, and what cannot be read has to be asked.
		if (program.givesBack || !shaders.every(read)) { finish(this, program); return; }
		const uniforms = new Map(), blocks = new Set();
		for (const shader of shaders) {
			for (const [name, size] of shader.takes.uniforms) uniforms.set(name, Math.max(size, uniforms.get(name) || 0));
			for (const name of shader.takes.blocks) blocks.add(name);
		}
		program.late.uniforms = [...uniforms].map(([name, size]) => ({ name: size > 1 ? name + '[0]' : name, size, type: 0 }));
		program.blocks = [...blocks];
	});
	replace('deleteProgram', (was) => function (program) {
		if (program && program.late) {
			waiting.delete(program);
			if (!program.late.started) {
				for (const shader of program.late.shaders) {
					shader.waitedFor--;
					if (shader.unwanted && !shader.waitedFor) real.deleteShader.call(this, shader);
				}
			}
			program.late = null;
		}
		was.call(this, program);
	});
	replace('getProgramParameter', (was) => function (program, what) {
		if (program.late) {
			if (what === LINK_STATUS) return true;
			if (what === ACTIVE_UNIFORMS) return program.late.uniforms.length;
			finish(this, program);
		}
		return was.call(this, program, what);
	});
	replace('getProgramInfoLog', (was) => function (program) { return program.late ? '' : was.call(this, program); });
	replace('getActiveUniform', (was) => function (program, index) {
		return program.late ? program.late.uniforms[index] : was.call(this, program, index);
	});
	replace('getUniformLocation', (was) => function (program, name) {
		return program.late ? { program, name, found: undefined } : was.call(this, program, name);
	});
	replace('getAttribLocation', (was) => function (program, name) {
		if (program.late) finish(this, program);
		return was.call(this, program, name);
	});
	// A program keeps the numbers it gave its blocks here, also once it is ready.
	replace('getUniformBlockIndex', (was) => function (program, name) {
		if (!program.blocks) return was.call(this, program, name);
		const index = program.blocks.indexOf(name);
		return index < 0 ? INVALID_INDEX : index;
	});
	replace('uniformBlockBinding', (was) => function (program, index, binding) {
		if (program.late) program.late.bindings.set(program.blocks[index], binding);
		else {
			const known = program.blocks ? real.getUniformBlockIndex.call(this, program, program.blocks[index]) : index;
			if (known !== INVALID_INDEX) was.call(this, program, known, binding);
		}
	});
	replace('useProgram', (was) => function (program) {
		this.programSet = program;
		if (!program || !program.late) was.call(this, program);
	});
	for (const set of Object.getOwnPropertyNames(gl).filter((name) => /^uniform(\d|Matrix)/.test(name))) {
		replace(set, (was) => function (place, ...values) {
			if (!place || !('found' in place)) { was.call(this, place, ...values); return; }
			if (!place.program.late) { was.call(this, find(this, place), ...values); return; }
			// The game hands over its whole memory and where in it to look, which will have changed by then.
			const isMatrix = set.startsWith('uniformMatrix'), list = isMatrix ? 1 : 0;
			if (ArrayBuffer.isView(values[list])) {
				const from = values[list + 1] || 0, length = values[list + 2] || values[list].length - from;
				const copy = values[list].slice(from, from + length);
				values = isMatrix ? [values[0], copy] : [copy];
			}
			place.program.late.values.set(place.name, [set, place, values]);
		});
	}
	for (const draw of ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced', 'drawRangeElements']) {
		replace(draw, (was) => function (...how) { if (canDraw(this)) was.apply(this, how); });
	}
})();
