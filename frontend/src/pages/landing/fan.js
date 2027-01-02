import {
    AmbientLight, BoxGeometry, Color, ExtrudeGeometry, Group, Mesh, MeshBasicMaterial, MeshPhysicalMaterial, PerspectiveCamera,
    PlaneGeometry, PMREMGenerator, Scene, Shape, ShapeGeometry, SRGBColorSpace, TextureLoader, WebGLRenderer,
} from 'three';
import { onDraw } from '../../components/motion/frame';
import { sky } from './leaving';
import athlete from '../../assets/hero/athlete.webp';
import checkin from '../../assets/hero/checkin.webp';
import coach from '../../assets/hero/coach.webp';
import parent from '../../assets/hero/parent.webp';
import plan from '../../assets/hero/plan.webp';

const SCREENS = [checkin, athlete, coach, plan, parent]; // left to right, the coach's squad in front
const W = 1.6;
const H = (W * 1083) / 640;
const RIM = 0.075; // glass showing around each screen
const THICK = 0.075;
const STEP = 0.175; // turn between two cards
const PIVOT = 3.9; // how far below the cards the hand is
const ROOM = { w: 5.4, h: 3.8 }; // what the camera must always see

const round = (w, h, r) => {
    const s = new Shape();
    const [x, y] = [-w / 2, -h / 2];
    s.moveTo(x + r, y).lineTo(x + w - r, y).absarc(x + w - r, y + r, r, -Math.PI / 2, 0).lineTo(x + w, y + h - r).absarc(x + w - r, y + h - r, r, 0, Math.PI / 2)
        .lineTo(x + r, y + h).absarc(x + r, y + h - r, r, Math.PI / 2, Math.PI).lineTo(x, y + r).absarc(x + r, y + r, r, Math.PI, Math.PI * 1.5);
    return s;
};

/** A dark room with soft lamps: what the glass reflects. */
function room(renderer) {
    const scene = new Scene();
    scene.background = new Color(0x04040c);
    const lamp = (x, y, z, w, h, power, lean = 0) => {
        const m = new Mesh(new BoxGeometry(w, h, 0.1), new MeshBasicMaterial({ color: new Color(0xeeeefa).multiplyScalar(power) }));
        m.position.set(x, y, z);
        m.lookAt(0, 0, 0);
        m.rotateZ(lean);
        scene.add(m);
    };
    lamp(-3.5, 4.5, 6, 6, 1.1, 9);
    lamp(6, 2, 3, 1.2, 6, 5);
    lamp(0, -6, 2, 7, 1, 2);
    lamp(-2.6, 1.2, 6, 0.9, 9, 1.1, -0.5); // the soft streak across the faces
    const maker = new PMREMGenerator(renderer);
    const map = maker.fromScene(scene, 0.035).texture;
    maker.dispose();
    scene.traverse((o) => { o.geometry?.dispose(); o.material?.dispose(); });
    return map;
}

/**
 * Draws the fan into `box` and returns a function that takes it all away.
 * Draws only while it can be seen. `onReady` is called with the first picture,
 * `onLost` if the browser takes the graphics away.
 */
export default async function fan(box, { onReady, onLost }) {
    const renderer = new WebGLRenderer({ alpha: true, antialias: true, powerPreference: 'low-power', failIfMajorPerformanceCaveat: true });
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.transmissionResolutionScale = 0.5;
    const canvas = renderer.domElement;
    canvas.setAttribute('aria-hidden', 'true');

    const scene = new Scene();
    scene.environment = room(renderer);
    scene.add(new AmbientLight(0xffffff, 0.15));
    const camera = new PerspectiveCamera(26, 1, 0.1, 40);

    const loader = new TextureLoader();
    const pictures = await Promise.all(SCREENS.map((src) => loader.loadAsync(src)));
    const glass = new MeshPhysicalMaterial({ color: 0xdfe0ff, transmission: 1, thickness: 0.16, ior: 1.45, roughness: 0.16, clearcoat: 1, clearcoatRoughness: 0.05, envMapIntensity: 0.9 });
    const edge = new MeshBasicMaterial({ color: 0xeeeefa, transparent: true, opacity: 0.6 });
    const slab = new ExtrudeGeometry(round(W + RIM * 2, H + RIM * 2, 0.2), { depth: THICK, bevelEnabled: true, bevelThickness: 0.018, bevelSize: 0.018, bevelSegments: 4, curveSegments: 14 });
    const face = new ShapeGeometry(round(W, H, 0.13), 14);
    const uv = face.attributes.uv;
    for (let i = 0; i < uv.count; i++) uv.setXY(i, uv.getX(i) / W + 0.5, uv.getY(i) / H + 0.5);
    const ring = round(W + RIM * 2 + 0.03, H + RIM * 2 + 0.03, 0.214);
    ring.holes.push(round(W + RIM * 2 + 0.002, H + RIM * 2 + 0.002, 0.2));
    const rim = new ShapeGeometry(ring, 14);

    // The canvas is see-through, so the glass is given the page's own colour to
    // look at: a wall that is drawn only into what the glass shows.
    const shade = (r, g, b) => new Color().setRGB(r / 255, g / 255, b / 255, SRGBColorSpace);
    const [night, day] = [shade(7, 8, 21), shade(241, 241, 251)];
    const wall = new Mesh(new PlaneGeometry(40, 40), new MeshBasicMaterial({ color: night.clone(), depthWrite: false }));
    wall.position.z = -4;
    wall.renderOrder = -1;
    wall.onBeforeRender = (r) => { wall.material.colorWrite = r.getRenderTarget() !== null; };
    scene.add(wall);

    const hand = new Group();
    scene.add(hand);
    const cards = pictures.map((map, i) => {
        map.colorSpace = SRGBColorSpace;
        map.anisotropy = Math.min(8, renderer.capabilities.getMaxAnisotropy());
        const screen = new Mesh(face, new MeshPhysicalMaterial({ map, emissiveMap: map, emissive: 0xffffff, emissiveIntensity: 0.95, color: 0x22222c, roughness: 0.7, clearcoat: 1, clearcoatRoughness: 0.06, envMapIntensity: 0.8 }));
        screen.position.z = THICK + 0.022;
        const light = new Mesh(rim, edge);
        light.position.z = THICK + 0.019;
        const card = new Group();
        card.add(new Mesh(slab, glass), screen, light);
        card.userData.at = i - (pictures.length - 1) / 2;
        hand.add(card);
        return card;
    });

    let open = 0; // 0 a closed hand, 1 the open fan
    let time = 0;
    const aim = { x: 0, y: 0 };
    const look = { x: 0, y: 0 };
    const place = () => {
        const k = 1 - (1 - open) ** 4;
        cards.forEach((card) => {
            const { at } = card.userData;
            const turn = -at * STEP * k;
            const lift = Math.sin(time * 0.9 + at * 1.1) * 0.035 * k;
            card.position.set(Math.sin(-turn) * PIVOT, (Math.cos(turn) - 1) * PIVOT + lift, -Math.abs(at) * 0.34 - (at > 0 ? 0.13 : 0));
            card.rotation.set(0, at * 0.07 * k, turn);
        });
        hand.position.set(-0.12, 0.26, 0);
        hand.rotation.set(-0.04 + look.y * 0.12 + Math.sin(time * 0.5) * 0.02, -0.26 * k + look.x * 0.18 + Math.sin(time * 0.35) * 0.06, -0.02);
    };
    const fit = () => {
        const { clientWidth: w, clientHeight: h } = box;
        if (!w || !h) return;
        renderer.setSize(w, h, false);
        camera.aspect = w / h;
        const half = Math.tan((camera.fov * Math.PI) / 360);
        camera.position.z = Math.max(ROOM.h / 2 / half, ROOM.w / 2 / half / camera.aspect);
        camera.updateProjectionMatrix();
    };

    let stop = null;
    let last = 0;
    let seen = false;
    const draw = (now) => {
        const gap = Math.min((now - last) / 1000, 0.05);
        last = now;
        time += gap;
        open = Math.min(1, open + gap / 1.5);
        const ease = 1 - Math.exp(-gap * 5);
        look.x += (aim.x - look.x) * ease;
        look.y += (aim.y - look.y) * ease;
        place();
        wall.material.color.lerpColors(night, day, sky.light);
        renderer.render(scene, camera);
    };
    const run = () => {
        const wanted = seen && !document.hidden;
        if (wanted && !stop) { last = performance.now(); stop = onDraw(draw); }
        if (!wanted && stop) { stop(); stop = null; }
    };
    const follow = (e) => { if (e.pointerType === 'mouse') { aim.x = (e.clientX / window.innerWidth) * 2 - 1; aim.y = (e.clientY / window.innerHeight) * 2 - 1; } };
    const lost = (e) => { e.preventDefault(); onLost(); };

    fit();
    place();
    await renderer.compileAsync(scene, camera);
    box.appendChild(canvas);
    const sizes = new ResizeObserver(() => { fit(); if (!stop) renderer.render(scene, camera); });
    sizes.observe(box);
    const sight = new IntersectionObserver(([e]) => { seen = e.isIntersecting; run(); });
    sight.observe(box);
    document.addEventListener('visibilitychange', run);
    window.addEventListener('pointermove', follow, { passive: true });
    canvas.addEventListener('webglcontextlost', lost);
    renderer.render(scene, camera);
    onReady();

    return () => {
        stop?.();
        stop = null;
        sizes.disconnect();
        sight.disconnect();
        document.removeEventListener('visibilitychange', run);
        window.removeEventListener('pointermove', follow);
        canvas.removeEventListener('webglcontextlost', lost);
        [slab, face, rim, glass, edge, wall.geometry, wall.material, scene.environment, ...pictures, ...cards.map((c) => c.children[1].material)].forEach((x) => x.dispose());
        renderer.dispose();
        canvas.remove();
    };
}
