// Runs web/late_shaders.js on a made-up WebGL that notes what it is asked.
'use strict';
const test = require('node:test');
const assert = require('node:assert');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const vm = require('node:vm');

const SOURCE = readFileSync(join(__dirname, '../web/late_shaders.js'), 'utf8');
const LINK_STATUS = 0x8B82, ACTIVE_UNIFORMS = 0x8B86, COMPLETION_STATUS = 0x91B1;
const VERTEX = `#ifdef USE_ADDITIVE_LIGHTING
#endif
layout(std140) uniform SceneData { //ubo:2
	float time;
};
uniform highp mat4 world;`;
const FRAGMENT = `const int MOST = 4;
uniform sampler2D picture; //texunit:0
layout(location = 0) uniform mediump vec4 colors[MOST];`;

function open({ parallel = true } = {}) {
	const log = [];
	class WebGL2RenderingContext {
		constructor() { this.ready = false; }
		createProgram() { return { shaders: [] }; }
		attachShader(program, shader) { program.shaders.push(shader); }
		getAttachedShaders(program) { return program.shaders; }
		getExtension() { return parallel ? {} : null; }
		isContextLost() { return false; }
		getProgramParameter(program, what) {
			if (what === COMPLETION_STATUS) return this.ready;
			return what === LINK_STATUS ? true : 0;
		}
		getUniformLocation(program, name) { return { real: name }; }
		getUniformBlockIndex(program, name) { return name === 'SceneData' ? 7 : 0xFFFFFFFF; }
	}
	for (const name of ['shaderSource', 'compileShader', 'getShaderParameter', 'getShaderInfoLog', 'deleteShader', 'detachShader',
		'transformFeedbackVaryings', 'linkProgram', 'deleteProgram', 'getProgramInfoLog', 'getActiveUniform', 'getAttribLocation',
		'uniformBlockBinding', 'useProgram', 'uniform1i', 'uniform4fv', 'uniformMatrix4fv', 'drawArrays', 'drawElements',
		'drawArraysInstanced', 'drawElementsInstanced', 'drawRangeElements']) {
		WebGL2RenderingContext.prototype[name] = function (...told) { log.push([name, ...told]); };
	}
	const window = {};
	vm.runInNewContext(SOURCE, { WebGL2RenderingContext, window, console, ArrayBuffer });
	const context = new WebGL2RenderingContext();
	const make = (vertex = VERTEX) => {
		const program = context.createProgram();
		for (const source of [vertex, FRAGMENT]) {
			const shader = {};
			context.shaderSource(shader, source);
			context.compileShader(shader);
			context.attachShader(program, shader);
		}
		context.linkProgram(program);
		return program;
	};
	return { context, window, log, make, count: (name) => log.filter((entry) => entry[0] === name).length };
}

test('a program that nothing is drawn with is never prepared', () => {
	const { context, make, count } = open();
	const program = make();
	assert.equal(context.getProgramParameter(program, LINK_STATUS), true);
	const names = Array.from({ length: context.getProgramParameter(program, ACTIVE_UNIFORMS) }, (_, i) => context.getActiveUniform(program, i));
	assert.deepEqual(names.map((it) => [it.name, it.size]), [['world', 1], ['picture', 1], ['colors[0]', 4]]);
	context.useProgram(program);
	context.deleteProgram(program);
	assert.equal(count('compileShader') + count('linkProgram') + count('useProgram'), 0);
});

test('it is prepared in the background, and draws once it is ready', () => {
	const { context, window, log, make, count } = open();
	const program = make();
	const memory = new Float32Array([0, 1, 2, 3, 4, 5]);
	context.useProgram(program);
	context.uniform1i(context.getUniformLocation(program, 'picture'), 3);
	context.uniform4fv(context.getUniformLocation(program, 'colors[0]'), memory, 1, 4);
	memory.fill(9);
	context.uniformBlockBinding(program, context.getUniformBlockIndex(program, 'SceneData'), 2);
	context.drawArrays(4, 0, 3);
	context.drawArrays(4, 0, 3);
	assert.equal(count('compileShader'), 2);
	assert.equal(count('linkProgram'), 1);
	assert.equal(count('drawArrays'), 0);
	assert.equal(window.shadersWaiting(), 1);
	context.ready = true;
	assert.equal(window.shadersWaiting(), 0);
	context.drawArrays(4, 0, 3);
	assert.equal(count('drawArrays'), 1);
	const told = (name) => log.find((entry) => entry[0] === name);
	assert.equal(told('uniform1i')[1].real, 'picture');
	assert.equal(told('uniform1i')[2], 3);
	assert.deepEqual([...told('uniform4fv')[2]], [1, 2, 3, 4]);
	assert.deepEqual(told('uniformBlockBinding').slice(2), [7, 2]);
});

test('what is drawn only once waits for its program', () => {
	for (const { context, make, count } of [open({ parallel: false }), open()]) {
		context.useProgram(make('uniform float sky;'));
		context.drawArrays(4, 0, 3);
		assert.equal(count('drawArrays'), 1);
	}
});

test('a browser that cannot prepare in the background still leaves nothing out', () => {
	const { context, window, make, count } = open({ parallel: false });
	context.useProgram(make());
	context.drawArrays(4, 0, 3);
	assert.equal(count('drawArrays'), 1);
	assert.equal(window.shadersWaiting(), 0);
});

test('a shader thrown away early lives until its program is prepared', () => {
	const { context, make, log } = open();
	const program = make();
	for (const shader of program.shaders) context.deleteShader(shader);
	context.useProgram(program);
	context.drawArrays(4, 0, 3);
	const order = log.map((entry) => entry[0]);
	assert.equal(order.filter((name) => name === 'deleteShader').length, 2);
	assert.ok(order.indexOf('deleteShader') > order.indexOf('linkProgram'));
});
