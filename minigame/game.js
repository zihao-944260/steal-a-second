"use strict";
const rewindSteps = 20;
class Run {
    constructor() {
        this.mode = 'ready';
        this.paused = false;
        this.chances = 3;
        this.passed = 0;
        this.close = 0;
        this.best = 0;
        this.time = 0;
        this.delay = 0;
        this.travel = 0;
        this.lastGate = -Infinity;
        this.spent = false;
        this.minGap = Infinity;
        this.message = '';
        this.ttl = 0;
        // Local phase history, including the starting sample and 60 previous ticks.
        this.history = [];
    }
    get pendulum() { return this.passed % 4 >= 2; }
    get needsTap() { return this.passed % 4 === 0 || this.passed % 4 === 2 || this.passed % 7 === 5; }
    get approach() { return Math.max(76, 132 - Math.floor(this.passed / 3) * 4); }
    get speed() { return 268 / this.approach; }
    get distance() { return (this.approach - this.time) * this.speed; }
    get phase() { return this.history[60]; }
    get ghost() { return this.history[0]; }
    get visiblePhase() {
        // Read every third recorded tick, in reverse order.
        return this.mode === 'reverse' ? this.history[this.delay * 3] : this.phase;
    }
    get score() { return this.passed * 100 + this.close * 25; }
    get period() { return this.passed % 3 === 2 ? 92 : 120; }
    // Height of the shutter or lateral displacement of the pendulum.
    motion(t) {
        return this.pendulum ? Math.sin(t * Math.PI / this.period) : .5 - .5 * Math.cos(t * 2 * Math.PI / this.period);
    }
    gap(t) {
        return this.pendulum ? Math.abs(this.motion(t)) * 86 - 37 : this.motion(t) * 131 - 85;
    }
    get canTap() {
        return this.mode === 'run' && !this.paused && !this.spent && this.chances > 0 && (Math.abs(this.distance) > 21 || this.gap(this.ghost) > 0);
    }
    tell(message, n = 48) { this.message = message; this.ttl = n; }
    prepare(retry = false) {
        this.time = 0;
        this.spent = false;
        this.minGap = Infinity;
        const rescue = retry && this.chances === 0;
        const edge = this.passed % 5 === 3 && !rescue;
        const offset = edge ? (this.pendulum ? .31 : .18) * this.period - Math.floor(21 / this.speed) : 0;
        const target = (this.needsTap && !rescue ? 60 : 0) + offset;
        const phase = this.period / 2 + target - this.approach;
        this.history = Array.from({ length: 61 }, (_, i) => phase + i - 60);
    }
    start() {
        this.passed = this.close = this.travel = this.ttl = 0;
        this.lastGate = -Infinity;
        this.chances = 3;
        this.paused = false;
        this.mode = 'run';
        this.prepare();
    }
    tap() {
        if (this.paused) {
            this.paused = false;
            return;
        }
        if (this.mode === 'ready' || this.mode === 'over') {
            this.start();
            return;
        }
        if (this.mode !== 'run' || this.spent)
            return;
        if (!this.canTap) {
            this.tell(this.chances ? '回退会撞上机关' : '沙漏已空', 26);
            return;
        }
        this.spent = true;
        this.chances--;
        this.delay = rewindSteps;
        this.mode = 'reverse';
        this.tell('倒退中  ·  −1 秒', rewindSteps);
    }
    tick() {
        if (this.paused || this.mode === 'ready' || this.mode === 'over')
            return;
        if (this.ttl > 0)
            this.ttl--;
        if (this.mode === 'reverse') {
            if (--this.delay === 0) {
                const dest = this.ghost;
                this.history = this.history.map((_, i) => dest - 60 + i);
                this.mode = 'run';
                this.tell('已回到一秒前', 24);
            }
            return;
        }
        if (this.mode === 'retry') {
            if (--this.delay === 0) {
                this.prepare(true);
                this.mode = 'run';
            }
            return;
        }
        this.travel += this.speed;
        this.time++;
        this.history.push(this.phase + 1);
        this.history.shift();
        if (Math.abs(this.distance) <= 21) {
            this.minGap = Math.min(this.minGap, this.gap(this.phase));
            if (this.minGap <= 0) {
                if (!this.chances) {
                    this.mode = 'over';
                    return;
                }
                if (!this.spent)
                    this.chances--;
                this.mode = 'retry';
                this.delay = 48;
                this.tell('时间碎裂 · 再试一次');
                return;
            }
        }
        if (this.distance < -21) {
            const near = this.minGap <= 13;
            const bonus = near && this.chances + Number(this.spent) < 5;
            this.chances = Math.min(5, this.chances + Number(this.spent) + Number(near));
            this.lastGate = this.travel + this.distance;
            this.close += Number(near);
            this.passed++;
            this.best = Math.max(this.best, this.score);
            this.tell(near ? '擦身而过' + (bonus ? '  +1' : '') : this.spent ? '沙漏已返还' : '安全通过');
            this.prepare();
        }
    }
}
// World axes: along the bridge, across it towards camera, and vertical.
// A unit on either ground axis has the same projected length.
const ISO = { x: 108, scale: .67, halfWidth: 80, slope: .5 };
function project(base, along, across = 0, up = 0) {
    const forward = along * ISO.scale;
    return { x: ISO.x + forward + across, y: base + (across - forward) * ISO.slope - up };
}
function drawStone(c, base, travel, stone) {
    const span = 540, w = ISO.halfWidth, s = ISO.slope;
    const origin = project(base, 0);
    c.save();
    c.translate(origin.x, origin.y);
    // Bridge atlas: the pavement is a horizontal plane, the arches a vertical one.
    for (let u = -(travel * ISO.scale) % span - span; u < 390; u += span) {
        if (u + span < -ISO.x - w)
            continue;
        c.save();
        c.transform(1, -s, 1, s, u, -s * u);
        c.drawImage(stone, 0, 61, 950, 13, 0, -w, span + 1, 13);
        for (let j = 0; j < 4; j++) {
            c.drawImage(stone, 0, 81, 950, 29, 0, -w + 12 + 34 * j, span + 1, 35);
        }
        c.drawImage(stone, 0, 110, 950, 10, 0, w - 12, span + 1, 12);
        c.restore();
        c.save();
        c.transform(1, -s, 0, 1, u + w, (w - u) * s);
        c.drawImage(stone, 0, 119, 950, 188, 0, -1, span + 1, 192);
        c.restore();
    }
    c.restore();
}
// One full left/right cycle in projected bridge pixels. During stance
// the contact point moves exactly as far as its paving stone.
const cycleLength = 60;
const stance = .34;
const legLength = 40;
const foreshorten = .8;
function runStride(travel) {
    const phase = (travel * ISO.scale / cycleLength) % 1;
    const wave = phase * Math.PI * 2;
    // Lowest hip shortly after landing. Full extension on toe-off.
    const lift = 2.1 * (1 - Math.cos(2 * wave - 1.48));
    const hip = 41.7 + lift;
    function step(offset) {
        const t = (phase + offset) % 1;
        const u = Math.max(0, (t - stance) / (1 - stance));
        const swing = Math.sin(Math.PI * u);
        const along = t <= stance ? (stance / 2 - t) * cycleLength :
            (u - .5) * stance * cycleLength - 9.55 * Math.sin(Math.PI * 2 * u);
        const height = swing * (14 + 9 * Math.cos(Math.PI * u));
        // Solve in the sagittal plane. Only then project both segments onto
        // the bridge axes, so a forward step does not shorten the femur.
        const dx = along / foreshorten, dy = hip - 5 - height;
        const reach = Math.hypot(dx, dy);
        const bend = Math.sqrt(Math.max(0, legLength ** 2 - reach ** 2)) / 2;
        const knee = (dx / 2 + bend * dy / reach) * foreshorten;
        const down = dy / 2 - bend * dx / reach;
        return { along, height, knee, down };
    }
    const left = step(0), right = step(.5);
    const drive = Math.sin(wave + Math.PI * .65);
    function arm(side) {
        // The right hand leads when the left foot extends. The elbow
        // trails the wrist on the forward swing and opens on the backswing.
        const swing = drive * side;
        const upper = -.38 + .92 * swing;
        const lower = upper + 1.59 + .18 * swing;
        const elbow = 15 * foreshorten * Math.sin(upper);
        const drop = 15 * Math.cos(upper);
        return { elbow, drop, hand: elbow + 14 * foreshorten * Math.sin(lower), wrist: drop + 14 * Math.cos(lower) };
    }
    return { left, right, lift, hip, drive, wave, far: arm(-1), near: arm(1) };
}
function drawRunner(c, img, foot, pose) {
    c.save();
    c.translate(foot.x, foot.y);
    const hipY = -pose.hip;
    const ink = '#311c1c';
    function segment(x, y, x2, y2, width, color) {
        c.lineWidth = width;
        c.strokeStyle = color;
        c.beginPath();
        c.moveTo(x, y);
        c.lineTo(x2, y2);
        c.stroke();
    }
    c.lineCap = 'round';
    function leg(side, step) {
        const hx = side * 5, hy = hipY + hx * ISO.slope;
        const ax = hx + step.along, ay = (hx - step.along) * ISO.slope - step.height - 5;
        const kx = hx + step.knee, ky = hy + step.down - step.knee * ISO.slope;
        const near = side > 0;
        segment(kx, ky, ax, ay, 8, ink);
        segment(kx, ky, ax, ay, 6, near ? '#cc885c' : '#996043');
        // Map the original trouser fabric onto the hip-to-knee segment.
        const thigh = Math.hypot(kx - hx, ky - hy);
        c.save();
        c.translate(hx, hy);
        c.rotate(Math.atan2(ky - hy, kx - hx) - Math.PI / 2);
        segment(0, 0, 0, thigh, 12, ink);
        c.beginPath();
        c.moveTo(-6, -2);
        c.lineTo(6, -2);
        c.lineTo(5, thigh + 3);
        c.lineTo(-5, thigh + 3);
        c.closePath();
        c.clip();
        c.transform(1, 0, .34, 1, 0, 0);
        c.drawImage(img, 120, 176, 57, 40, -15, -2, 20, thigh + 6);
        c.restore();
        segment(kx, ky, kx + (ax - kx) * .22, ky + (ay - ky) * .22, 9, near ? '#513329' : '#38231f');
        segment(ax, ay, ax + (kx - ax) * .42, ay + (ky - ay) * .42, 8, ink);
        segment(ax, ay, ax + (kx - ax) * .38, ay + (ky - ay) * .38, 6, '#79482a');
        c.save();
        c.translate(ax, ay);
        c.rotate(Math.min(1, step.height / 14) * (.72 - .5 * Math.tanh(step.along / 6)));
        c.beginPath();
        c.moveTo(-4, -4);
        c.lineTo(2, -3);
        c.lineTo(6, -9);
        c.lineTo(12, -10);
        c.lineTo(12, 1);
        c.lineTo(-4, 7);
        c.closePath();
        c.clip();
        c.drawImage(img, 202, 170, 46, 45, -4, -10, 16, 16);
        c.restore();
    }
    function arm(side, joint) {
        const near = side > 0;
        const shoulder = 3 + side * 9.5 + side * pose.drive * 2;
        const sy = hipY - 23 + side * 4 - side * pose.drive;
        const ex = shoulder + joint.elbow, ey = sy + joint.drop - joint.elbow * ISO.slope;
        const wx = shoulder + joint.hand, wy = sy + joint.wrist - joint.hand * ISO.slope;
        segment(shoulder, sy, ex, ey, 10, ink);
        segment(shoulder, sy, ex, ey, 8.5, near ? '#dbc09a' : '#b59171');
        segment(shoulder - 1, sy - 1, ex - 1, ey - 1, 3, near ? '#ffebcb' : '#e0be96');
        // Use the sleeve folds from the painted character between shoulder and elbow.
        c.save();
        c.translate(shoulder, sy);
        c.rotate(Math.atan2(ey - sy, ex - shoulder) - Math.PI / 2);
        const length = Math.hypot(ex - shoulder, ey - sy);
        c.beginPath();
        c.rect(-4.5, -2, 9, length + 3);
        c.clip();
        c.drawImage(img, 120, 85, 26, 21, -5, -2, 10, length + 3);
        c.restore();
        segment(ex, ey, wx, wy, 6, ink);
        segment(ex, ey, wx, wy, 4.6, near ? '#edb27f' : '#bd8054');
        segment(ex, ey, ex + (wx - ex) * .21, ey + (wy - ey) * .21, 8, ink);
        segment(ex, ey, ex + (wx - ex) * .21, ey + (wy - ey) * .21, 7, '#d5ad82');
        segment(ex - .7, ey - .7, ex + (wx - ex) * .18, ey + (wy - ey) * .18, 4, '#f1d9ae');
        segment(wx, wy, wx + (ex - wx) * .38, wy + (ey - wy) * .38, 7, '#502b1d');
        c.save();
        c.translate(wx, wy);
        c.rotate(Math.atan2(wy - ey, wx - ex) + Math.PI / 2);
        c.drawImage(img, 231, 68, 24, 29, -5, -6, 10, 12);
        c.restore();
    }
    arm(-1, pose.far);
    leg(-1, pose.left);
    leg(1, pose.right);
    c.save();
    c.translate(0, hipY);
    c.rotate(-.14 + .035 * pose.drive);
    c.scale(.355, .355);
    c.translate(-165, -164);
    function part(poly, px, py, rotation) {
        c.save();
        c.translate(px, py);
        c.rotate(rotation);
        c.translate(-px, -py);
        c.beginPath();
        c.moveTo(poly[0], poly[1]);
        for (let i = 2; i < poly.length; i += 2)
            c.lineTo(poly[i], poly[i + 1]);
        c.closePath();
        c.clip();
        c.drawImage(img, 0, 0, img.width / 3, img.height, 0, 0, 300, 300);
        c.restore();
    }
    part([134, 0, 270, 0, 232, 63, 218, 71, 204, 104, 195, 140, 184, 176, 166, 184, 129, 179, 120, 164, 146, 114, 151, 82], 165, 164, 0);
    c.restore();
    arm(1, pose.near);
    c.save();
    c.translate(0, hipY);
    c.rotate(-.14 + .035 * pose.drive);
    c.scale(.355, .355);
    c.translate(-165, -164);
    part([0, 143, 94, 139, 142, 102, 175, 86, 205, 88, 138, 140, 112, 204, 0, 238], 166, 100, .09 * Math.sin(pose.wave * 2));
    c.restore();
    c.restore();
}
function label(c, s, x, y, size, color = '#fff0cb') {
    c.save();
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    c.font = 'bold ' + size + 'px serif';
    c.fillStyle = color;
    c.shadowColor = '#190a18';
    c.shadowBlur = 5;
    c.shadowOffsetY = 2;
    c.fillText(s, x, y);
    c.restore();
}
function plate(c, x, y, w, h, primary = false) {
    const r = h / 2;
    c.save();
    c.beginPath();
    c.arc(x + w / 2 - r, y, r, -Math.PI / 2, Math.PI / 2);
    c.arc(x - w / 2 + r, y, r, Math.PI / 2, Math.PI * 1.5);
    c.closePath();
    const g = c.createLinearGradient(0, y - r, 0, y + r);
    g.addColorStop(0, primary ? '#be5739' : '#553546');
    g.addColorStop(.45, primary ? '#872d28' : '#301b29');
    g.addColorStop(1, '#230f1c');
    c.fillStyle = g;
    c.fill();
    c.strokeStyle = '#542716';
    c.lineWidth = 5;
    c.stroke();
    c.strokeStyle = '#f2c679';
    c.lineWidth = 2;
    c.stroke();
    c.restore();
}
function draw(c, g, h, hud, town, sheet, bridge, runner) {
    const ready = g.mode === 'ready', over = g.mode === 'over', base = h * .69;
    const sprite = (sx, sy, w, b, x, y, dw, dh) => c.drawImage(sheet, sx * .625, sy * .625, w * .625, b * .625, x, y, dw, dh);
    const skyWidth = h * town.width / town.height;
    c.drawImage(town, -Math.min(skyWidth - 390, skyWidth * .06 + g.travel * .035), 0, skyWidth, h);
    const tint = c.createLinearGradient(0, 0, 0, h);
    tint.addColorStop(0, 'rgba(29,12,39,.38)');
    tint.addColorStop(.4, 'rgba(46,25,59,.32)');
    tint.addColorStop(1, 'rgba(19,7,30,.78)');
    c.fillStyle = tint;
    c.fillRect(0, 0, 390, h);
    drawStone(c, base, g.travel, bridge);
    const { x, y } = project(base, g.distance);
    const foot = project(base, 0);
    const s = ISO.slope;
    function shadow(x, y, rx, ry) {
        c.save();
        c.transform(1, -s, 1, s, x, y);
        c.fillStyle = 'rgba(35,12,27,.44)';
        c.beginPath();
        c.ellipse(0, 0, rx, ry, 0, 0, Math.PI * 2);
        c.fill();
        c.restore();
    }
    for (const side of [-63, 63]) {
        const p = project(base, g.distance, side);
        shadow(p.x, p.y, 15, 17);
    }
    const stride = runStride(g.travel);
    shadow(foot.x, foot.y, 23 - stride.lift * .45, 9);
    function hero() { drawRunner(c, runner, foot, stride); }
    if (g.distance < 0)
        hero();
    c.save();
    c.transform(1, s, 0, 1, x, y);
    const cyan = '#76fff2';
    function mechanism(t, ghost) {
        c.save();
        const a = g.motion(t);
        if (ghost) {
            c.shadowColor = cyan;
            c.shadowBlur = 9;
        }
        if (g.pendulum) {
            const lateral = 86 * a;
            c.translate(0, -178);
            c.strokeStyle = ghost ? cyan : '#dfa74f';
            c.lineWidth = ghost ? 2 : 6;
            c.beginPath();
            c.moveTo(0, 0);
            const drop = Math.sqrt(135 * 135 - lateral * lateral);
            c.lineTo(lateral, drop);
            c.stroke();
            c.translate(lateral, drop);
            c.transform(1, -s, 0, 1, 0, 0);
            c.beginPath();
            c.arc(0, 0, 23, 0, Math.PI * 2);
            c.fillStyle = ghost ? 'rgba(58,242,240,.26)' : '#71281f';
            c.fill();
            c.stroke();
            label(c, '✦', 0, 0, 26, ghost ? cyan : '#ffda7f');
        }
        else {
            const bottom = -131 * a;
            if (ghost) {
                c.fillStyle = 'rgba(39,255,242,.25)';
                c.strokeStyle = cyan;
                c.lineWidth = 2;
                c.beginPath();
                c.moveTo(-51, bottom - 42);
                c.quadraticCurveTo(0, bottom - 83, 51, bottom - 42);
                for (let k = 51; k > -51; k -= 17) {
                    c.lineTo(k, bottom - 10);
                    c.lineTo(k - 8.5, bottom);
                    c.lineTo(k - 17, bottom - 10);
                }
                c.closePath();
                c.fill();
                c.stroke();
                for (let i = -40; i <= 40; i += 20)
                    c.fillRect(i, bottom - 47, 2, 39);
            }
            else {
                c.beginPath();
                c.rect(-56, -178, 112, 182);
                c.clip();
                sprite(566, 459, 402, 484, -55, bottom - 148, 110, 150);
            }
        }
        c.restore();
    }
    const arch = () => sprite(58, 405, 400, 592, -80, -230, 160, 232);
    // The back edge of the jamb is one short step farther down the road.
    c.save();
    c.translate(9, -9);
    arch();
    c.restore();
    if (g.mode === 'reverse') {
        for (let tail = 1; tail <= 3; tail++) {
            const sample = g.delay * 3 + tail * 5;
            if (sample > 60)
                break;
            c.globalAlpha = .32 / tail;
            mechanism(g.history[sample], true);
        }
        c.globalAlpha = 1;
    }
    mechanism(ready ? 0 : g.visiblePhase, false);
    arch();
    if ((!g.spent && g.chances && !over) || g.mode === 'reverse')
        mechanism(ready ? 60 : g.ghost, true);
    c.restore();
    if (g.distance >= 0) {
        hero();
        // The near jamb remains in front while crossing the threshold.
        if (g.distance < 85) {
            c.save();
            c.transform(1, s, 0, 1, x, y);
            c.beginPath();
            c.rect(48, -136, 36, 145);
            c.clip();
            arch();
            c.restore();
        }
    }
    const previous = project(base, g.lastGate - g.travel);
    if (previous.x > -85) {
        c.save();
        c.transform(1, s, 0, 1, previous.x, previous.y);
        arch();
        c.restore();
    }
    if (g.mode === 'reverse' || g.mode === 'retry') {
        c.fillStyle = g.mode === 'reverse' ? 'rgba(80,255,239,.17)' : 'rgba(150,21,16,.23)';
        c.fillRect(0, 0, 390, h);
    }
    for (let i = 0; i < Math.max(1, g.chances); i++) {
        c.globalAlpha = g.chances ? 1 : .38;
        sprite(1152, 478, 255, 457, 14 + i * 33, hud - 25, 29, 52);
        c.globalAlpha = 1;
    }
    if (!g.chances)
        label(c, '0', 29, hud, 20);
    if (!ready) {
        plate(c, 276, hud, 91, 34);
        label(c, String(g.score).padStart(4, '0'), 276, hud, 20);
        plate(c, 356, hud, 38, 38);
        label(c, 'Ⅱ', 356, hud, 18);
    }
    if (ready || over || g.paused) {
        if (!ready) {
            c.fillStyle = 'rgba(24,9,31,.55)';
            c.fillRect(0, 0, 390, h);
        }
        const titleY = ready ? Math.max(hud + 62, h * .225) : h * .39;
        label(c, ready ? '偷 一 秒' : over ? '时间耗尽' : '时间暂停', 195, titleY, ready ? 49 : 36);
        label(c, ready ? '钟 表 小 镇   ·   最 佳  ' + g.best : over ? '得分 ' + g.score + '   ·   最佳 ' + g.best + '   ·   擦身 ' + g.close + ' 次' : '已通过 ' + g.passed + ' 道机关', 195, titleY + 43, 16);
        plate(c, 195, h * .81, 202, 53, true);
        label(c, ready ? '开始冒险' : over ? '再来一局' : '继续冒险', 195, h * .81, 22);
        label(c, '✦', 116, h * .81, 17);
        label(c, '✦', 274, h * .81, 17);
        if (ready)
            label(c, '轻触屏幕，让机关倒退一秒', 195, h * .88, 15);
    }
    else {
        const hint = g.ttl ? g.message : g.spent ? '本次已回退' : !g.chances ? '沙漏已空' : g.passed === 1 ? '门会升起，直接通过' : g.canTap && g.gap(g.ghost) > 0 ? '轻触回退一秒' : '观察青色残影';
        plate(c, 195, h * .84, 222, 38);
        label(c, hint, 195, h * .84, 16, g.canTap ? cyan : '#fff0cb');
    }
}
function launch() {
    var _a;
    const canvas = wx.createCanvas();
    const info = wx.getWindowInfo ? wx.getWindowInfo() : wx.getSystemInfoSync();
    const scale = 390 / info.windowWidth;
    const height = info.windowHeight * scale;
    const ratio = Math.min(2, info.pixelRatio) / scale;
    canvas.width = Math.round(390 * ratio);
    canvas.height = Math.round(height * ratio);
    const c = canvas.getContext('2d');
    c.scale(ratio, ratio);
    const hud = Math.max(38, (((_a = wx.getMenuButtonBoundingClientRect) === null || _a === void 0 ? void 0 : _a.call(wx).bottom) || 60) * scale + 30);
    const game = new Run();
    game.prepare();
    const key = 'steal.best.v1';
    try {
        const value = Number(wx.getStorageSync(key));
        if (Number.isSafeInteger(value) && value > 0)
            game.best = value;
    }
    catch (_b) { }
    let saved = game.best;
    const art = {};
    let loaded = 0, failed = false;
    for (const file of ['town.jpg', 'sheet.png', 'bridge.png', 'runner.png']) {
        const img = wx.createImage();
        art[file] = img;
        img.onload = () => loaded++;
        img.onerror = () => failed = true;
        img.src = 'art/' + file;
    }
    let last = 0, elapsed = 0, hidden = false;
    wx.onHide(() => { hidden = true; if (game.mode !== 'ready' && game.mode !== 'over')
        game.paused = true; });
    wx.onShow(() => { hidden = false; last = elapsed = 0; });
    wx.onTouchStart((e) => {
        if (hidden || loaded !== 4 || e.touches.length !== 1)
            return;
        const { clientX, clientY } = e.touches[0];
        const x = clientX * scale, y = clientY * scale;
        if (game.paused || game.mode === 'over' || game.mode === 'ready') {
            if (Math.abs(x - 195) < 106 && Math.abs(y - height * .81) < 31)
                game.tap();
        }
        else if (x > 332 && Math.abs(y - hud) < 30)
            game.paused = true;
        else
            game.tap();
    });
    function frame(now) {
        requestAnimationFrame(frame);
        if (hidden)
            return;
        if (loaded < 4) {
            c.fillStyle = '#20162b';
            c.fillRect(0, 0, 390, height);
            label(c, failed ? '素材加载失败，请重新启动' : '钟表小镇 · 加载中', 195, height / 2, 18);
            return;
        }
        now = now || Date.now();
        elapsed += last ? Math.min(100, now - last) : 0;
        last = now;
        while (elapsed >= 1000 / 60) {
            game.tick();
            elapsed -= 1000 / 60;
        }
        if (saved !== game.best) {
            saved = game.best;
            try {
                wx.setStorageSync(key, saved);
            }
            catch (_a) { }
        }
        draw(c, game, height, hud, art['town.jpg'], art['sheet.png'], art['bridge.png'], art['runner.png']);
    }
    requestAnimationFrame(frame);
}
launch();
