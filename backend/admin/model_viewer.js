// Draws the game's models in the browser, from what frontend/tools/export_library.gd
// writes. The shader does what the game's own do in plain daylight, without shadows. As the
// game does in a browser, it reckons light with colors just as they are on the screen.
'use strict';

// These four belong with export_library.gd.
const CORNER_BYTES = 28;
const COLOR_ONE = 255 / 64;
const LOOKS = { picture: 0, car: 1, rough: 2, leaves: 3, plant: 4, pool: 5, plain: 6 };
// PixelSize.PER_UNIT
const PIXELS_PER_UNIT = 40 / 1.21;

const VERTEX_SHADER = `#version 300 es
layout(location = 0) in vec3 point;
layout(location = 1) in vec3 normal;
layout(location = 2) in vec2 uv;
layout(location = 3) in vec4 color;
uniform mat4 view;
uniform vec4 place; // where the piece stands, and how it is turned
uniform float size;
out vec3 at;
out vec3 facing;
out vec2 pixel;
out vec3 shade;
void main() {
  float c = cos(place.w), s = sin(place.w);
  mat3 turn = mat3(c, 0.0, -s, 0.0, 1.0, 0.0, s, 0.0, c);
  at = (turn * point + place.xyz) * size;
  facing = turn * normal;
  pixel = uv;
  shade = color.rgb * ${COLOR_ONE};
  gl_Position = view * vec4(at, 1.0);
}`;

const FRAGMENT_SHADER = `#version 300 es
precision highp float;
precision highp int;
in vec3 at;
in vec3 facing;
in vec2 pixel;
in vec3 shade;
uniform sampler2D picture;
uniform int look;
uniform vec3 tint;
uniform bool tinted; // for plants: not the ground's own green
uniform float level; // the picture's brightest or average light
uniform vec3 eye;
uniform vec4 pool;
uniform float size;
out vec4 result;

const vec3 SUN = vec3(0.32, 0.82, -0.47);
const vec3 SUN_COLOR = vec3(0.98, 0.95, 0.9);
const vec3 SKY = vec3(0.275, 0.31, 0.4);

float hash(vec2 p) { return fract(sin(dot(mod(p, 512.0), vec2(127.1, 311.7))) * 43758.5453); }

// As map/yards/pool.gdshader, with the water still.
vec3 pool_color() {
  vec2 half_size = pool.xy;
  vec2 on = (floor(at.xz / size * ${PIXELS_PER_UNIT}) + 0.5) / ${PIXELS_PER_UNIT};
  vec3 sight = normalize(at - eye);
  vec2 lean = sight.xz / max(-sight.y, 0.2) * 0.8;
  vec2 to_side = (half_size - on * sign(lean)) / max(abs(lean), vec2(0.0001));
  float down = min(to_side.x, to_side.y);
  bool on_x = to_side.x < to_side.y;
  for (int i = 0; i < 4 && pool.z > 0.0; i++) {
    vec2 way = vec2(i < 2 ? 1.0 : -1.0, i % 2 == 0 ? 1.0 : -1.0);
    float speed = dot(way, lean);
    if (speed > 0.0001) down = min(down, (half_size.x + half_size.y - pool.z - dot(way, on)) / speed);
  }
  bool floor_met = down > 1.7;
  down = clamp(down, 0.0, 1.7);
  vec2 spot = on + lean * down;
  vec2 tile = floor_met ? spot : vec2(on_x ? spot.y : spot.x, down);
  vec2 grid = fract(tile * 2.5);
  vec3 color = mix(vec3(0.50, 0.66, 0.70), vec3(0.62, 0.76, 0.78), hash(floor(tile * 2.5)));
  if (grid.x < 0.1 || grid.y < 0.1) color *= 0.78;
  if (!floor_met) color *= on_x ? 0.72 : 0.85;
  if (down > 0.28) {
    float under = down - 0.28;
    vec3 clear_water = color * exp(-under * vec3(1.2, 0.5, 0.38));
    vec3 green_water = mix(vec3(0.07, 0.115, 0.04), color * vec3(0.4, 0.55, 0.22), exp(-under * 2.2));
    color = mix(clear_water, green_water, pool.w);
    if (pool.w > 0.5 && hash(floor(on * ${PIXELS_PER_UNIT} / 2.0)) < 0.09) color = vec3(0.16, 0.24, 0.06);
  }
  return color;
}

void main() {
  vec3 normal = normalize(facing);
  vec4 texel = texture(picture, pixel);
  vec3 color = shade * tint;
  float glow = 0.0;
  if (look == 0) {
    if (texel.a < 0.5) discard;
    color *= texel.rgb;
  } else if (look == 1) {
    color = texel.a < 0.75 ? color * texel.rgb : texel.rgb;
  } else if (look == 2) {
    vec3 n = abs(normal);
    vec2 on = n.y > max(n.x, n.z) ? at.xz : (n.x > n.z ? vec2(at.z, -at.y) : vec2(at.x, -at.y));
    vec3 rough = texture(picture, on * ${PIXELS_PER_UNIT} / float(textureSize(picture, 0).x)).rgb;
    color *= mix(0.5, 1.25, clamp(dot(rough, vec3(0.3, 0.59, 0.11)) / level, 0.0, 1.0));
  } else if (look == 3) {
    if (texel.a < 0.5) discard;
    color *= mix(0.42, 1.5, texel.r);
    glow = 0.25;
  } else if (look == 4) {
    if (texel.a < 0.5) discard;
    vec3 own = texel.rgb;
    bool green = own.g > own.r && own.g > own.b;
    vec3 grass = tinted ? pow(tint, vec3(2.2)) * dot(own, vec3(0.3, 0.59, 0.11)) / level : own;
    color = green ? grass * 1.25 : own;
    normal = vec3(0.0, 1.0, 0.0);
  } else if (look == 5) {
    color = pool_color();
  }
  vec3 light = SKY + SUN_COLOR * max(dot(normal, normalize(SUN)), 0.0);
  result = vec4(color * (light + glow), 1.0);
}`;

const FLOOR_VERTEX = `#version 300 es
layout(location = 0) in vec2 corner;
uniform mat4 view;
uniform float reach;
out vec2 at;
void main() { at = corner * reach; gl_Position = view * vec4(at.x, -0.01, at.y, 1.0); }`;
const FLOOR_FRAGMENT = `#version 300 es
precision highp float;
in vec2 at;
uniform float reach;
out vec4 result;
void main() {
  vec2 near = abs(fract(at + 0.5) - 0.5) / fwidth(at);
  float line = 1.0 - clamp(min(near.x, near.y), 0.0, 1.0);
  float strength = line * 0.3 * (1.0 - smoothstep(0.6, 1.0, length(at) / reach));
  result = vec4(vec3(strength), strength);
}`;

function program(gl, vertex, fragment) {
  const made = gl.createProgram();
  for (const [kind, source] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]]) {
    const shader = gl.createShader(kind);
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS) && !gl.isContextLost()) throw new Error(gl.getShaderInfoLog(shader));
    gl.attachShader(made, shader);
  }
  gl.linkProgram(made);
  if (!gl.getProgramParameter(made, gl.LINK_STATUS) && !gl.isContextLost()) throw new Error(gl.getProgramInfoLog(made));
  const uniforms = {};
  for (let i = 0; i < gl.getProgramParameter(made, gl.ACTIVE_UNIFORMS); i++) {
    const { name } = gl.getActiveUniform(made, i);
    uniforms[name] = gl.getUniformLocation(made, name);
  }
  return { made, uniforms };
}

// One matrix that looks from `eye` at `target` and gives depth. Column by column, as WebGL wants.
function sightOf(eye, target, slope, aspect, near, far) {
  const norm = (v) => { const l = Math.hypot(...v); return v.map((n) => n / l); };
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const back = norm(eye.map((n, i) => n - target[i]));
  const right = norm(cross([0, 1, 0], back));
  const up = cross(back, right);
  const depth = (far + near) / (near - far);
  const shift = (2 * far * near) / (near - far);
  const rows = [
    [...right.map((n) => n / slope / aspect), -dot(right, eye) / slope / aspect],
    [...up.map((n) => n / slope), -dot(up, eye) / slope],
    [...back.map((n) => n * depth), -dot(back, eye) * depth + shift],
    [...back.map((n) => -n), dot(back, eye)],
  ];
  return new Float32Array([0, 1, 2, 3].flatMap((column) => rows.map((row) => row[column])));
}

// How far from its middle a box has to be seen from for all its corners to be in view.
function closest(low, high, middle, yaw, pitch, slope) {
  let far = 0;
  for (let corner = 0; corner < 8; corner++) {
    const [x, y, z] = low.map((n, axis) => ((corner >> axis) & 1 ? high[axis] : n) - middle[axis]);
    const across = Math.cos(yaw) * x - Math.sin(yaw) * z;
    const out = -Math.sin(yaw) * x - Math.cos(yaw) * z;
    const up = y * Math.cos(pitch) - out * Math.sin(pitch);
    const towards = y * Math.sin(pitch) + out * Math.cos(pitch);
    far = Math.max(far, towards + Math.max(Math.abs(across), Math.abs(up)) / slope);
  }
  return far;
}

// What the game does to the color of anything that was not built in code.
const darkened = (value) => (value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4);

// Browsers allow only a few WebGL canvases, so one draws everything and each picture is
// copied from it.
class ModelViewer {
  // `addressOf` turns the name of a file in the library into its address.
  constructor(library, addressOf) {
    this.library = library;
    this.addressOf = addressOf;
    this.files = {};
    this.pictures = {};
    this.canvas = document.createElement('canvas');
    this.canvas.addEventListener('webglcontextlost', (event) => event.preventDefault());
    this.canvas.addEventListener('webglcontextrestored', () => {
      this.start();
      this.onRestored?.();
    });
    this.gl = this.canvas.getContext('webgl2', { antialias: true, alpha: true, premultipliedAlpha: true, preserveDrawingBuffer: true });
    if (!this.gl) throw new Error('This browser cannot draw 3D models.');
    this.start();
  }

  start() {
    const { gl } = this;
    this.model = program(gl, VERTEX_SHADER, FRAGMENT_SHADER);
    this.floor = program(gl, FLOOR_VERTEX, FLOOR_FRAGMENT);
    this.square = gl.createVertexArray();
    gl.bindVertexArray(this.square);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
    this.blank = this.upload(new Uint8Array([255, 255, 255, 255]));
    for (const file of Object.values(this.files)) if (file.bytes) this.lay(file);
    for (const picture of Object.values(this.pictures)) if (picture.image) picture.texture = this.upload(picture.image);
  }

  upload(image) {
    const { gl } = this;
    const texture = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, texture);
    gl.pixelStorei(gl.UNPACK_COLORSPACE_CONVERSION_WEBGL, gl.NONE);
    if (image instanceof Uint8Array) gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, image);
    else gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, image);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST);
    return texture;
  }

  // Gives a file's corners to the graphics card.
  lay(file) {
    const { gl } = this;
    file.corners = gl.createVertexArray();
    gl.bindVertexArray(file.corners);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ARRAY_BUFFER, file.bytes, gl.STATIC_DRAW);
    for (const [index, size, type, isShare, from] of [[0, 3, gl.FLOAT, false, 0], [1, 3, gl.BYTE, true, 12], [2, 2, gl.FLOAT, false, 16], [3, 4, gl.UNSIGNED_BYTE, true, 24]]) {
      gl.enableVertexAttribArray(index);
      gl.vertexAttribPointer(index, size, type, isShare, CORNER_BYTES, from);
    }
  }

  async read(address) {
    const reply = await fetch(address, { redirect: 'manual' });
    if (!reply.ok) throw new Error('The models could not be loaded. Reload the page to try again.');
    return reply.arrayBuffer();
  }

  // Gets what a thing is made of, in all its shapes.
  async load(thing) {
    const surfaces = Object.values(thing.looks).flat().flatMap(([mesh]) => this.library.meshes[mesh]);
    const once = (kept, name, start) => {
      if (!kept[name]) {
        const entry = (kept[name] = {});
        entry.ready = start(entry).catch((error) => {
          delete kept[name];
          throw error;
        });
      }
      return kept[name].ready;
    };
    await Promise.all([
      ...new Set(surfaces.map(({ file }) => file)),
    ].map((name) => once(this.files, name, async (file) => {
      file.bytes = await this.read(this.addressOf(`${name}.bin`));
      this.lay(file);
    })).concat([...new Set(surfaces.map(({ picture }) => picture).filter(Boolean))].map((name) => once(this.pictures, name, async (picture) => {
      const image = new Image();
      image.src = this.addressOf(`${name}.png`);
      await image.decode();
      picture.image = image;
      picture.texture = this.upload(image);
    }))));
  }

  piecesOf(thing, options) {
    return thing.looks[thing.options.map(({ id }) => options[id]).join('|')];
  }

  // { low, high } corners of the box round a thing at its usual size, and its triangles.
  boundsOf(thing, options) {
    const low = [Infinity, Infinity, Infinity];
    const high = [-Infinity, -Infinity, -Infinity];
    let triangles = 0;
    for (const [mesh, , x, y, z, turn] of this.piecesOf(thing, options)) {
      const c = Math.cos(turn);
      const s = Math.sin(turn);
      for (const { file, first, count } of this.library.meshes[mesh]) {
        const view = new DataView(this.files[file].bytes, first * CORNER_BYTES, count * CORNER_BYTES);
        triangles += count / 3;
        for (let i = 0; i < count; i++) {
          const [px, py, pz] = [0, 4, 8].map((offset) => view.getFloat32(i * CORNER_BYTES + offset, true));
          [px * c + pz * s + x, py + y, pz * c - px * s + z].forEach((n, axis) => {
            low[axis] = Math.min(low[axis], n);
            high[axis] = Math.max(high[axis], n);
          });
        }
      }
    }
    return { low, high, triangles };
  }

  // Draws a thing on a 2D canvas, as big as that is. `made` is { options, colors, size }, and
  // `from` where it is seen from: { yaw, pitch, zoom, floor }. The thing must be loaded.
  draw(target, thing, made, { yaw = 0.6, pitch = 0.35, zoom = 1, floor = false } = {}) {
    const { gl, canvas } = this;
    if (gl.isContextLost()) return;
    // Drawn at twice the size, for smooth edges on leaves too.
    const width = Math.min(target.width * 2, 2400);
    const height = Math.round((width * target.height) / target.width);
    if (canvas.width < width || canvas.height < height) {
      canvas.width = Math.max(canvas.width, width);
      canvas.height = Math.max(canvas.height, height);
    }
    gl.viewport(0, 0, width, height);
    gl.clearColor(0, 0, 0, 0);
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    gl.enable(gl.DEPTH_TEST);
    gl.disable(gl.CULL_FACE);

    // As far off as its usual size fits, so that a change of size can be seen.
    const { low, high } = this.boundsOf(thing, made.options);
    const middle = low.map((n, i) => (n + high[i]) / 2);
    const reach = Math.max(Math.hypot(...high.map((n, i) => n - low[i])) / 2, 0.05);
    const slope = Math.tan(0.28);
    const aspect = width / height;
    const narrow = slope * Math.min(aspect, 1);
    // On the floor it is turned, so nearly all of the ball round it has to fit. A small picture stays
    // as it is, and only the corners of the box do.
    const distance = (floor ? (reach * 0.92) / Math.sin(Math.atan(narrow)) : closest(low, high, middle, yaw, pitch, narrow / 1.08)) / zoom;
    const eye = [middle[0] - Math.sin(yaw) * Math.cos(pitch) * distance, middle[1] + Math.sin(pitch) * distance, middle[2] - Math.cos(yaw) * Math.cos(pitch) * distance];
    const view = sightOf(eye, middle, slope, aspect, distance * 0.05, distance + reach * 12);

    const { made: shader, uniforms } = this.model;
    gl.useProgram(shader);
    gl.uniformMatrix4fv(uniforms.view, false, view);
    gl.uniform3fv(uniforms.eye, eye);
    gl.uniform1f(uniforms.size, made.size);
    gl.activeTexture(gl.TEXTURE0);
    for (const [mesh, ownPart, x, y, z, turn] of this.piecesOf(thing, made.options)) {
      gl.uniform4f(uniforms.place, x, y, z, turn);
      for (const surface of this.library.meshes[mesh]) {
        const picture = this.pictures[surface.picture];
        const { brightest, average } = this.library.pictures[surface.picture] || {};
        const part = thing.parts.find(({ id }) => id === (surface.part ?? ownPart));
        const color = made.colors[part?.id] || part?.colors[0] || 'ffffff';
        const amounts = [0, 2, 4].map((from) => parseInt(color.slice(from, from + 2), 16) / 255);
        gl.uniform3fv(uniforms.tint, part?.darkened ? amounts.map(darkened) : amounts);
        gl.uniform1i(uniforms.tinted, Number(color !== 'ffffff'));
        gl.uniform1i(uniforms.look, LOOKS[surface.look]);
        gl.uniform1f(uniforms.level, brightest || average || 1);
        gl.uniform4fv(uniforms.pool, surface.pool || [0, 0, 0, 0]);
        gl.bindTexture(gl.TEXTURE_2D, picture ? picture.texture : this.blank);
        gl.bindVertexArray(this.files[surface.file].corners);
        gl.drawArrays(gl.TRIANGLES, surface.first, surface.count);
      }
    }
    if (floor) {
      gl.useProgram(this.floor.made);
      gl.uniformMatrix4fv(this.floor.uniforms.view, false, view);
      gl.uniform1f(this.floor.uniforms.reach, Math.max(Math.ceil(reach * 1.6), 2));
      gl.enable(gl.BLEND);
      gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
      gl.depthMask(false);
      gl.bindVertexArray(this.square);
      gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
      gl.depthMask(true);
      gl.disable(gl.BLEND);
    }
    const flat = target.getContext('2d');
    flat.clearRect(0, 0, target.width, target.height);
    flat.imageSmoothingQuality = 'high';
    // WebGL counts from the bottom.
    flat.drawImage(canvas, 0, canvas.height - height, width, height, 0, 0, target.width, target.height);
  }
}
