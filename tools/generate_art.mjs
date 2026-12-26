import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("../assets/art", import.meta.url));
for (const sub of ["", "chars", "portraits", "scenes", "props"]) {
  fs.mkdirSync(path.join(root, sub), { recursive: true });
}

const INK = "#2b1d14";

function writeSvg(rel, w, h, body, defs = "") {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">
${defs ? `<defs>${defs}</defs>` : ""}
${body}
</svg>`;
  fs.writeFileSync(path.join(root, rel), svg, "utf8");
}

// App Icon
writeSvg("icon.svg", 128, 128, `
  <rect x="6" y="6" width="116" height="116" rx="22" fill="#8f2d22" stroke="#e8c374" stroke-width="6"/>
  <circle cx="64" cy="64" r="42" fill="none" stroke="#f2d68d" stroke-width="5"/>
  <ellipse cx="64" cy="64" rx="42" ry="18" fill="none" stroke="#f2d68d" stroke-width="3.5" transform="rotate(-28 64 64)"/>
  <ellipse cx="64" cy="64" rx="42" ry="18" fill="none" stroke="#f2d68d" stroke-width="3.5" transform="rotate(28 64 64)"/>
  <circle cx="64" cy="64" r="10" fill="#f2d68d"/>
`);

// ============================================================
// 1. THREE-HEAD-TALL (三头身) CHARACTER SPRITES & PORTRAITS
// ============================================================
function makeCharacter(spec) {
  const {
    id, skin = "#fae1c3", hair = "#2a2220", robeMain, robeTrim, sash,
    pants = "#4a3e35", accent = "#d4a64a", broad = false,
    hairStyle = "topknot", beard = false, scar = false,
    weapon = "sword", headwear = "none", bgTone = "#d9c59e", eyeStyle = "bright"
  } = spec;

  const bw = broad ? 56 : 44;
  const cx = 80;

  let backAccessory = "";
  if (weapon === "sword") {
    backAccessory = `
      <g transform="rotate(-24 80 118)">
        <rect x="75" y="40" width="10" height="92" rx="3" fill="#466963" stroke="${INK}" stroke-width="3"/>
        <rect x="66" y="122" width="28" height="8" rx="3" fill="#d8ae54" stroke="${INK}" stroke-width="2.5"/>
        <rect x="76" y="130" width="8" height="22" rx="3" fill="#704229" stroke="${INK}" stroke-width="2.5"/>
        <circle cx="80" cy="154" r="5" fill="#e6c46d" stroke="${INK}" stroke-width="2"/>
      </g>`;
  } else if (weapon === "pack") {
    backAccessory = `
      <rect x="44" y="96" width="72" height="50" rx="10" fill="#9a6b3e" stroke="${INK}" stroke-width="3"/>
      <line x1="46" y1="114" x2="114" y2="114" stroke="${INK}" stroke-width="2.5"/>
      <circle cx="52" cy="104" r="7" fill="#d6b467" stroke="${INK}" stroke-width="2"/>
      <circle cx="108" cy="104" r="7" fill="#b84a36" stroke="${INK}" stroke-width="2"/>`;
  } else if (weapon === "bow") {
    backAccessory = `
      <path d="M108 66 Q134 114 108 162" fill="none" stroke="#855128" stroke-width="6" stroke-linecap="round"/>
      <line x1="108" y1="68" x2="108" y2="160" stroke="#e9dcc2" stroke-width="2"/>
      <line x1="56" y1="74" x2="46" y2="118" stroke="#6c4527" stroke-width="4"/>
      <polygon points="56,70 50,82 61,80" fill="#c94534"/>`;
  }

  let frontWeapon = "";
  if (weapon === "hammer") {
    frontWeapon = `
      <g transform="rotate(14 116 122)">
        <rect x="112" y="42" width="9" height="118" rx="4" fill="#6b4226" stroke="${INK}" stroke-width="2.8"/>
        <polygon points="94,30 138,30 144,46 138,62 94,62 88,46" fill="#9b7843" stroke="${INK}" stroke-width="3.2"/>
        <polygon points="98,35 134,35 138,46 134,57 98,57 94,46" fill="#c69c56" opacity="0.7"/>
        <circle cx="116" cy="46" r="5" fill="#4f3924"/>
      </g>`;
  } else if (weapon === "axe") {
    frontWeapon = `
      <g transform="rotate(16 118 122)">
        <rect x="112" y="46" width="8" height="114" rx="3" fill="#523624" stroke="${INK}" stroke-width="2.8"/>
        <path d="M116 54 Q146 42 148 76 Q142 92 116 86 Z" fill="#6f7a82" stroke="${INK}" stroke-width="3"/>
        <path d="M138 52 Q147 64 142 82" fill="none" stroke="#d9e4ea" stroke-width="3"/>
      </g>`;
  } else if (weapon === "shield") {
    frontWeapon = `
      <circle cx="114" cy="134" r="24" fill="#7c5332" stroke="${INK}" stroke-width="3.2"/>
      <circle cx="114" cy="134" r="18" fill="none" stroke="#9aa3a8" stroke-width="4"/>
      <circle cx="114" cy="134" r="6" fill="#c9a45c" stroke="${INK}" stroke-width="2"/>`;
  } else if (weapon === "sabre") {
    frontWeapon = `
      <g transform="rotate(24 114 128)">
        <path d="M112 72 Q128 96 118 134 L108 134 Q114 98 106 78 Z" fill="#b4bfc4" stroke="${INK}" stroke-width="2.8"/>
        <rect x="104" y="132" width="18" height="5" rx="2" fill="#c59944" stroke="${INK}" stroke-width="2"/>
        <rect x="109" y="137" width="7" height="16" rx="2" fill="#6b3528" stroke="${INK}" stroke-width="2"/>
      </g>`;
  } else if (weapon === "cane") {
    frontWeapon = `
      <path d="M114 92 Q122 80 128 90 L118 176" fill="none" stroke="#7c522c" stroke-width="6" stroke-linecap="round"/>
      <path d="M114 92 Q122 80 128 90 L118 176" fill="none" stroke="${INK}" stroke-width="1.5" stroke-linecap="round"/>`;
  } else if (weapon === "jug") {
    frontWeapon = `
      <ellipse cx="113" cy="138" rx="13" ry="15" fill="#b5673b" stroke="${INK}" stroke-width="2.8"/>
      <rect x="108" y="119" width="10" height="7" rx="2" fill="#d98952" stroke="${INK}" stroke-width="2.2"/>
      <path d="M104 136 Q113 142 122 136" fill="none" stroke="#f0d9a8" stroke-width="2.5"/>`;
  } else if (weapon === "scroll") {
    frontWeapon = `
      <rect x="104" y="116" width="18" height="28" rx="4" fill="#f2e4c2" stroke="${INK}" stroke-width="2.5"/>
      <line x1="101" y1="118" x2="125" y2="118" stroke="#8a4b2a" stroke-width="4" stroke-linecap="round"/>
      <line x1="101" y1="142" x2="125" y2="142" stroke="#8a4b2a" stroke-width="4" stroke-linecap="round"/>`;
  } else if (weapon === "basket") {
    frontWeapon = `
      <path d="M98 134 L124 134 L120 154 L102 154 Z" fill="#c79752" stroke="${INK}" stroke-width="2.5"/>
      <path d="M101 134 Q111 118 121 134" fill="none" stroke="#8f622c" stroke-width="3"/>`;
  }

  let hairBack = "";
  let hairFront = "";
  if (hairStyle === "topknot") {
    hairBack = `<circle cx="${cx}" cy="24" r="13" fill="${hair}" stroke="${INK}" stroke-width="3"/>
      <path d="M${cx-12} 28 Q${cx} 22 ${cx+12} 28" fill="none" stroke="${accent}" stroke-width="5"/>
      <path d="M${cx+10} 26 Q${cx+26} 34 ${cx+22} 54" fill="none" stroke="${accent}" stroke-width="4.5" stroke-linecap="round"/>`;
    hairFront = `<path d="M${cx-30} 58 Q${cx-30} 26 ${cx} 26 Q${cx+30} 26 ${cx+30} 58 Q${cx+18} 44 ${cx+8} 54 Q${cx} 42 ${cx-10} 54 Q${cx-20} 44 ${cx-30} 58 Z" fill="${hair}" stroke="${INK}" stroke-width="3"/>`;
  } else if (hairStyle === "spiky") {
    hairBack = `<polygon points="${cx-34},54 ${cx-38},26 ${cx-16},32 ${cx},14 ${cx+18},30 ${cx+38},24 ${cx+34},56" fill="${hair}" stroke="${INK}" stroke-width="3" stroke-linejoin="round"/>`;
    hairFront = `<path d="M${cx-31} 54 Q${cx-26} 28 ${cx} 26 Q${cx+26} 28 ${cx+31} 54 L${cx+22} 44 L${cx+10} 50 L${cx} 40 L${cx-12} 50 L${cx-22} 44 Z" fill="${hair}" stroke="${INK}" stroke-width="2.8"/>
      <rect x="${cx-31}" y="42" width="62" height="9" rx="4" fill="#c73528" stroke="${INK}" stroke-width="2.5"/>`;
  } else if (hairStyle === "bun") {
    hairBack = `<circle cx="${cx}" cy="24" r="14" fill="${hair}" stroke="${INK}" stroke-width="3"/>
      <line x1="${cx-24}" y1="26" x2="${cx+24}" y2="20" stroke="#e2b453" stroke-width="4" stroke-linecap="round"/>
      <circle cx="${cx+24}" cy="20" r="4" fill="#c83c2c" stroke="${INK}" stroke-width="1.5"/>`;
    hairFront = `<path d="M${cx-30} 62 Q${cx-32} 28 ${cx} 28 Q${cx+32} 28 ${cx+30} 62 Q${cx+16} 46 ${cx} 50 Q${cx-16} 46 ${cx-30} 62 Z" fill="${hair}" stroke="${INK}" stroke-width="3"/>`;
  } else if (hairStyle === "elder") {
    hairBack = `<circle cx="${cx}" cy="25" r="11" fill="${hair}" stroke="${INK}" stroke-width="3"/>
      <rect x="${cx-14}" y="22" width="28" height="10" rx="4" fill="#544234" stroke="${INK}" stroke-width="2.5"/>`;
    hairFront = `<path d="M${cx-30} 60 Q${cx-30} 28 ${cx} 28 Q${cx+30} 28 ${cx+30} 60 Q${cx+18} 44 ${cx} 48 Q${cx-18} 44 ${cx-30} 60 Z" fill="${hair}" stroke="${INK}" stroke-width="3"/>`;
  } else if (hairStyle === "scarf") {
    hairFront = `<path d="M${cx-33} 64 Q${cx-34} 24 ${cx} 24 Q${cx+34} 24 ${cx+33} 64 Q${cx+20} 44 ${cx} 46 Q${cx-20} 44 ${cx-33} 64 Z" fill="${accent}" stroke="${INK}" stroke-width="3"/>`;
  } else if (hairStyle === "bandana") {
    hairBack = `<path d="M${cx+26} 46 L${cx+42} 54 L${cx+38} 66" fill="${accent}" stroke="${INK}" stroke-width="2.5"/>`;
    hairFront = `<path d="M${cx-32} 54 Q${cx-30} 26 ${cx} 26 Q${cx+30} 26 ${cx+32} 54 Z" fill="${accent}" stroke="${INK}" stroke-width="3"/>
      <path d="M${cx-30} 50 Q${cx} 44 ${cx+30} 50" fill="none" stroke="${INK}" stroke-width="2.5"/>`;
  }

  let hat = "";
  if (headwear === "bamboo_hat") {
    hat = `<path d="M${cx-48} 44 Q${cx} 12 ${cx+48} 44 Q${cx} 52 ${cx-48} 44 Z" fill="#d9b468" stroke="${INK}" stroke-width="3"/>
      <path d="M${cx-34} 42 Q${cx} 22 ${cx+34} 42" fill="none" stroke="#9e7838" stroke-width="2"/>`;
  } else if (headwear === "courier_cap") {
    hat = `<rect x="${cx-24}" y="22" width="48" height="22" rx="6" fill="#322d2b" stroke="${INK}" stroke-width="3"/>
      <rect x="${cx-26}" y="38" width="52" height="7" rx="3" fill="#c43b2b" stroke="${INK}" stroke-width="2.2"/>`;
  } else if (headwear === "fur_helm") {
    hat = `<path d="M${cx-33} 52 Q${cx-32} 22 ${cx} 20 Q${cx+32} 22 ${cx+33} 52 Z" fill="#463a35" stroke="${INK}" stroke-width="3"/>
      <path d="M${cx-30} 36 L${cx-42} 20 L${cx-22} 28 Z" fill="#e6dcc8" stroke="${INK}" stroke-width="2.5"/>
      <path d="M${cx+30} 36 L${cx+42} 20 L${cx+22} 28 Z" fill="#e6dcc8" stroke="${INK}" stroke-width="2.5"/>`;
  }

  const eyes = eyeStyle === "fierce"
    ? `<ellipse cx="${cx-12}" cy="64" rx="4.5" ry="5" fill="#231610"/>
       <ellipse cx="${cx+12}" cy="64" rx="4.5" ry="5" fill="#231610"/>
       <circle cx="${cx-10.5}" cy="62" r="1.7" fill="#fff"/>
       <circle cx="${cx+13.5}" cy="62" r="1.7" fill="#fff"/>
       <line x1="${cx-20}" y1="53" x2="${cx-6}" y2="58" stroke="${INK}" stroke-width="3.4" stroke-linecap="round"/>
       <line x1="${cx+20}" y1="53" x2="${cx+6}" y2="58" stroke="${INK}" stroke-width="3.4" stroke-linecap="round"/>`
    : `<ellipse cx="${cx-12}" cy="64" rx="4.8" ry="6" fill="#231610"/>
       <ellipse cx="${cx+12}" cy="64" rx="4.8" ry="6" fill="#231610"/>
       <circle cx="${cx-10.2}" cy="61.5" r="2" fill="#fff"/>
       <circle cx="${cx+13.8}" cy="61.5" r="2" fill="#fff"/>
       <path d="M${cx-19} 55 Q${cx-12} 51 ${cx-6} 55" fill="none" stroke="${INK}" stroke-width="2.6" stroke-linecap="round"/>
       <path d="M${cx+6} 55 Q${cx+12} 51 ${cx+19} 55" fill="none" stroke="${INK}" stroke-width="2.6" stroke-linecap="round"/>`;

  const beardSvg = beard
    ? `<path d="M${cx-18} 76 Q${cx} 112 ${cx+18} 76 Q${cx} 84 ${cx-18} 76 Z" fill="${hair}" stroke="${INK}" stroke-width="2.5"/>`
    : `<path d="M${cx-7} 77 Q${cx} ${eyeStyle === "fierce" ? 73 : 82} ${cx+7} 77" fill="none" stroke="${INK}" stroke-width="2.4" stroke-linecap="round"/>`;

  const scarSvg = scar
    ? `<path d="M${cx+8} 54 L${cx+18} 74" stroke="#a6362d" stroke-width="2.6" stroke-linecap="round"/>`
    : "";

  const pauldrons = broad
    ? `<ellipse cx="${cx-28}" cy="108" rx="13" ry="11" fill="${accent}" stroke="${INK}" stroke-width="3"/>
       <ellipse cx="${cx+28}" cy="108" rx="13" ry="11" fill="${accent}" stroke="${INK}" stroke-width="3"/>`
    : "";

  const bodySvg = `
    <ellipse cx="${cx}" cy="182" rx="${broad ? 40 : 32}" ry="11" fill="#2c2219" opacity="0.28"/>
    ${backAccessory}
    <!-- Boots / Legs -->
    <rect x="${cx-18}" y="156" width="14" height="24" rx="6" fill="${pants}" stroke="${INK}" stroke-width="3"/>
    <rect x="${cx+4}" y="156" width="14" height="24" rx="6" fill="${pants}" stroke="${INK}" stroke-width="3"/>
    <!-- Torso Robe (3-head-tall compact tunic) -->
    <path d="M${cx - bw/2} 102 Q${cx} 95 ${cx + bw/2} 102 L${cx + bw/2 + 6} 162 Q${cx} 169 ${cx - bw/2 - 6} 162 Z" fill="${robeMain}" stroke="${INK}" stroke-width="3.2" stroke-linejoin="round"/>
    <!-- Crossed Hanfu Collar -->
    <path d="M${cx-14} 100 L${cx+6} 130 L${cx+16} 100" fill="${robeTrim}" stroke="${INK}" stroke-width="2.6" stroke-linejoin="round"/>
    <!-- Sash / Belt -->
    <rect x="${cx - bw/2 - 1}" y="132" width="${bw + 2}" height="12" rx="4" fill="${sash}" stroke="${INK}" stroke-width="2.6"/>
    <circle cx="${cx}" cy="138" r="5" fill="${accent}" stroke="${INK}" stroke-width="2"/>
    <!-- Sleeves & Hands -->
    <path d="M${cx - bw/2} 106 L${cx - bw/2 - 12} 134 L${cx - bw/2 + 2} 138 L${cx - bw/2 + 6} 116" fill="${robeMain}" stroke="${INK}" stroke-width="2.8" stroke-linejoin="round"/>
    <circle cx="${cx - bw/2 - 5}" cy="138" r="6.5" fill="${skin}" stroke="${INK}" stroke-width="2.5"/>
    <path d="M${cx + bw/2} 106 L${cx + bw/2 + 12} 134 L${cx + bw/2 - 2} 138 L${cx + bw/2 - 6} 116" fill="${robeMain}" stroke="${INK}" stroke-width="2.8" stroke-linejoin="round"/>
    <circle cx="${cx + bw/2 + 5}" cy="138" r="6.5" fill="${skin}" stroke="${INK}" stroke-width="2.5"/>
    ${pauldrons}
    ${frontWeapon}
    <!-- Big Expressive Head (1/3 height = Three-Head-Tall) -->
    ${hairBack}
    <ellipse cx="${cx}" cy="64" rx="30" ry="29" fill="${skin}" stroke="${INK}" stroke-width="3.2"/>
    <ellipse cx="${cx-18}" cy="71" rx="5.5" ry="3.2" fill="#e58c7a" opacity="0.45"/>
    <ellipse cx="${cx+18}" cy="71" rx="5.5" ry="3.2" fill="#e58c7a" opacity="0.45"/>
    ${eyes}
    ${scarSvg}
    ${beardSvg}
    ${hairFront}
    ${hat}
  `;
  writeSvg(`chars/${id}.svg`, 160, 200, bodySvg);

  // Hand-painted Portrait Medallion (200x200)
  const portSvg = `
    <defs>
      <radialGradient id="bg_${id}" cx="50%" cy="40%" r="65%">
        <stop offset="0%" stop-color="#f7ecd4"/>
        <stop offset="100%" stop-color="${bgTone}"/>
      </radialGradient>
      <clipPath id="clip_${id}">
        <rect x="8" y="8" width="184" height="184" rx="20"/>
      </clipPath>
    </defs>
    <rect x="6" y="6" width="188" height="188" rx="22" fill="url(#bg_${id})" stroke="#6b4a2b" stroke-width="5"/>
    <g clip-path="url(#clip_${id})" transform="translate(-26, 4) scale(1.58)">
      ${bodySvg}
    </g>
    <rect x="8" y="8" width="184" height="184" rx="20" fill="none" stroke="#d8b56b" stroke-width="3"/>
  `;
  writeSvg(`portraits/${id}.svg`, 200, 200, portSvg);
}

const CHAR_SPECS = [
  { id: "lin_qingyun", robeMain: "#3d7a74", robeTrim: "#f1e4c6", sash: "#b8432e", accent: "#e5be5c", hairStyle: "topknot", weapon: "sword", bgTone: "#9fc0b5" },
  { id: "xu_chu", robeMain: "#9b2e26", robeTrim: "#d99d43", sash: "#3a2a20", accent: "#cf9f48", broad: true, hairStyle: "spiky", weapon: "hammer", eyeStyle: "fierce", bgTone: "#d89c74" },
  { id: "elder_zhou", hair: "#dcd8cf", robeMain: "#7b6248", robeTrim: "#e8dac0", sash: "#4e3c2c", accent: "#c7a35e", hairStyle: "elder", beard: true, weapon: "cane", bgTone: "#ccb892" },
  { id: "liu_erniang", robeMain: "#c4624c", robeTrim: "#f5e9d0", sash: "#436073", accent: "#e2b859", hairStyle: "bun", weapon: "jug", bgTone: "#dfb19a" },
  { id: "merchant_chen", robeMain: "#4c6d8a", robeTrim: "#e9d7b0", sash: "#8d5b34", accent: "#d9b468", hairStyle: "topknot", headwear: "bamboo_hat", weapon: "pack", bgTone: "#a8bfd0" },
  { id: "refugee_woman", hair: "#9b958b", robeMain: "#7e786c", robeTrim: "#cfc4ae", sash: "#5e5043", accent: "#8c9c87", hairStyle: "scarf", weapon: "basket", bgTone: "#c4beae" },
  { id: "courier_ashun", robeMain: "#5e7448", robeTrim: "#ead7b1", sash: "#b23b2c", accent: "#d7a94e", headwear: "courier_cap", weapon: "scroll", bgTone: "#b6c79f" },
  { id: "bandit_boss", robeMain: "#3c302c", robeTrim: "#752b24", sash: "#8f6532", accent: "#9e7a47", broad: true, hairStyle: "spiky", headwear: "fur_helm", scar: true, eyeStyle: "fierce", weapon: "axe", bgTone: "#a37b72" },
  { id: "bandit_shield", robeMain: "#5d4637", robeTrim: "#8f7558", sash: "#3a2c24", accent: "#8c352b", broad: true, hairStyle: "bandana", eyeStyle: "fierce", weapon: "shield", bgTone: "#b3927d" },
  { id: "bandit_blade", robeMain: "#4a4f42", robeTrim: "#7f684e", sash: "#7a3028", accent: "#a84434", hairStyle: "bandana", eyeStyle: "fierce", weapon: "sabre", bgTone: "#9ea691" },
  { id: "bandit_archer", robeMain: "#475743", robeTrim: "#877657", sash: "#4a3828", accent: "#6d7f4b", hairStyle: "bandana", eyeStyle: "fierce", weapon: "bow", bgTone: "#95ab8e" },
];
for (const s of CHAR_SPECS) makeCharacter(s);

// ============================================================
// 2. HAND-PAINTED TOWN PROPS & BUILDINGS (Y-SORTABLE)
// ============================================================

// Zuiyue Tavern Building (440x360)
writeSvg("props/tavern_building.svg", 440, 360, `
  <!-- Ground Contact Shadow -->
  <ellipse cx="220" cy="336" rx="195" ry="20" fill="#2c1f14" opacity="0.28"/>
  <!-- Stone Foundation -->
  <polygon points="36,312 404,312 414,336 26,336" fill="#9c9382" stroke="${INK}" stroke-width="3.5"/>
  <line x1="80" y1="312" x2="76" y2="336" stroke="${INK}" stroke-width="2" opacity="0.5"/>
  <line x1="150" y1="312" x2="148" y2="336" stroke="${INK}" stroke-width="2" opacity="0.5"/>
  <line x1="290" y1="312" x2="292" y2="336" stroke="${INK}" stroke-width="2" opacity="0.5"/>
  <line x1="358" y1="312" x2="362" y2="336" stroke="${INK}" stroke-width="2" opacity="0.5"/>
  <!-- Main First Floor Wall -->
  <rect x="46" y="182" width="348" height="130" fill="#efe2c4" stroke="${INK}" stroke-width="3.5"/>
  <!-- Timber Pillars -->
  <rect x="48" y="182" width="18" height="130" fill="#7c4627" stroke="${INK}" stroke-width="3"/>
  <rect x="148" y="182" width="16" height="130" fill="#7c4627" stroke="${INK}" stroke-width="3"/>
  <rect x="276" y="182" width="16" height="130" fill="#7c4627" stroke="${INK}" stroke-width="3"/>
  <rect x="374" y="182" width="18" height="130" fill="#7c4627" stroke="${INK}" stroke-width="3"/>
  <!-- Warm Glowing Open Doorway -->
  <rect x="168" y="218" width="104" height="94" rx="4" fill="#422414" stroke="${INK}" stroke-width="3"/>
  <rect x="176" y="226" width="88" height="86" fill="url(#doorGlow)"/>
  <!-- Doorway steps -->
  <rect x="158" y="312" width="124" height="12" fill="#b7ad9b" stroke="${INK}" stroke-width="2.5"/>
  <rect x="150" y="324" width="140" height="12" fill="#a29785" stroke="${INK}" stroke-width="2.5"/>
  <!-- Lattice Windows Left & Right -->
  <g stroke="${INK}" stroke-width="2.5">
    <rect x="78" y="220" width="58" height="54" fill="#d9a857"/>
    <line x1="107" y1="220" x2="107" y2="274"/>
    <line x1="78" y1="247" x2="136" y2="247"/>
    <rect x="304" y="220" width="58" height="54" fill="#d9a857"/>
    <line x1="333" y1="220" x2="333" y2="274"/>
    <line x1="304" y1="247" x2="362" y2="247"/>
  </g>
  <!-- Lower Eaves Roof -->
  <path d="M18 196 Q220 176 422 196 L396 146 L44 146 Z" fill="url(#roofTile)" stroke="${INK}" stroke-width="3.5" stroke-linejoin="round"/>
  ${Array.from({length: 13}, (_, i) => `<line x1="${52 + i*28}" y1="148" x2="${36 + i*31}" y2="192" stroke="#362822" stroke-width="2" opacity="0.45"/>`).join("")}
  <!-- Second Story Loft -->
  <rect x="86" y="88" width="268" height="62" fill="#ead9b5" stroke="${INK}" stroke-width="3.2"/>
  <rect x="86" y="88" width="14" height="62" fill="#7c4627" stroke="${INK}" stroke-width="2.5"/>
  <rect x="340" y="88" width="14" height="62" fill="#7c4627" stroke="${INK}" stroke-width="2.5"/>
  <rect x="118" y="102" width="44" height="36" fill="#dca955" stroke="${INK}" stroke-width="2.5"/>
  <rect x="278" y="102" width="44" height="36" fill="#dca955" stroke="${INK}" stroke-width="2.5"/>
  <!-- Plaque Frame (Label rendered in Godot for crisp calligraphy) -->
  <rect x="160" y="158" width="120" height="36" rx="4" fill="#4e2618" stroke="#e4bc63" stroke-width="3"/>
  <rect x="165" y="163" width="110" height="26" rx="2" fill="none" stroke="#a67c37" stroke-width="1.2"/>
  <!-- Upper Sweeping Roof -->
  <path d="M40 104 Q220 84 400 104 L350 38 Q220 26 90 38 Z" fill="url(#roofTile)" stroke="${INK}" stroke-width="3.8" stroke-linejoin="round"/>
  <path d="M84 38 Q220 22 356 38" fill="none" stroke="#c89f54" stroke-width="6" stroke-linecap="round"/>
  ${Array.from({length: 11}, (_, i) => `<line x1="${100 + i*24}" y1="40" x2="${68 + i*30}" y2="98" stroke="#362822" stroke-width="2" opacity="0.45"/>`).join("")}
  <!-- Hanging Red Lanterns -->
  <g>
    <line x1="158" y1="194" x2="158" y2="212" stroke="${INK}" stroke-width="2"/>
    <ellipse cx="158" cy="222" rx="11" ry="14" fill="#df4b32" stroke="${INK}" stroke-width="2.4"/>
    <ellipse cx="158" cy="222" rx="5" ry="10" fill="#ffbe57" opacity="0.55"/>
    <line x1="282" y1="194" x2="282" y2="212" stroke="${INK}" stroke-width="2"/>
    <ellipse cx="282" cy="222" rx="11" ry="14" fill="#df4b32" stroke="${INK}" stroke-width="2.4"/>
    <ellipse cx="282" cy="222" rx="5" ry="10" fill="#ffbe57" opacity="0.55"/>
  </g>
  <!-- Wine Banner Pole -->
  <line x1="398" y1="112" x2="430" y2="112" stroke="#6b4226" stroke-width="4"/>
  <polygon points="406,112 432,112 432,172 419,162 406,172" fill="#c93e2b" stroke="${INK}" stroke-width="2.5"/>
  <circle cx="419" cy="138" r="7" fill="none" stroke="#f7da84" stroke-width="2.2"/>
`, `
  <linearGradient id="roofTile" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0%" stop-color="#c45c3e"/>
    <stop offset="100%" stop-color="#7c3322"/>
  </linearGradient>
  <linearGradient id="doorGlow" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0%" stop-color="#8e4e24"/>
    <stop offset="100%" stop-color="#e8a94e"/>
  </linearGradient>
`);

// Elder House (360x280)
writeSvg("props/elder_house.svg", 360, 280, `
  <ellipse cx="180" cy="260" rx="164" ry="16" fill="#2c1f14" opacity="0.26"/>
  <rect x="42" y="138" width="276" height="118" fill="#ece0c7" stroke="${INK}" stroke-width="3.5"/>
  <rect x="34" y="244" width="292" height="16" fill="#9a9180" stroke="${INK}" stroke-width="3"/>
  <rect x="148" y="168" width="64" height="76" fill="#6b3e24" stroke="${INK}" stroke-width="3"/>
  <line x1="180" y1="168" x2="180" y2="244" stroke="${INK}" stroke-width="2.5"/>
  <circle cx="172" cy="208" r="3.5" fill="#d9b25a"/>
  <circle cx="188" cy="208" r="3.5" fill="#d9b25a"/>
  <!-- Red Couplets -->
  <rect x="132" y="172" width="12" height="58" fill="#b93629" stroke="${INK}" stroke-width="1.8"/>
  <rect x="216" y="172" width="12" height="58" fill="#b93629" stroke="${INK}" stroke-width="1.8"/>
  <!-- Windows -->
  <rect x="66" y="176" width="48" height="44" fill="#90a5a8" stroke="${INK}" stroke-width="2.5"/>
  <line x1="90" y1="176" x2="90" y2="220" stroke="${INK}" stroke-width="2"/>
  <line x1="66" y1="198" x2="114" y2="198" stroke="${INK}" stroke-width="2"/>
  <rect x="246" y="176" width="48" height="44" fill="#90a5a8" stroke="${INK}" stroke-width="2.5"/>
  <line x1="270" y1="176" x2="270" y2="220" stroke="${INK}" stroke-width="2"/>
  <line x1="246" y1="198" x2="294" y2="198" stroke="${INK}" stroke-width="2"/>
  <!-- Blue-Grey Tile Roof -->
  <path d="M16 146 Q180 126 344 146 L296 68 Q180 56 64 68 Z" fill="url(#slateRoof)" stroke="${INK}" stroke-width="3.6" stroke-linejoin="round"/>
  ${Array.from({length: 11}, (_, i) => `<line x1="${74 + i*21}" y1="70" x2="${44 + i*27}" y2="140" stroke="#223038" stroke-width="2" opacity="0.45"/>`).join("")}
  <rect x="132" y="128" width="96" height="28" rx="4" fill="#403125" stroke="#d9b462" stroke-width="2.5"/>
`, `
  <linearGradient id="slateRoof" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0%" stop-color="#697f8e"/>
    <stop offset="100%" stop-color="#3c4d5a"/>
  </linearGradient>
`);

// Merchant Stall (220x175)
writeSvg("props/merchant_stall.svg", 220, 175, `
  <ellipse cx="110" cy="160" rx="95" ry="12" fill="#2b1e14" opacity="0.25"/>
  <rect x="30" y="66" width="10" height="90" fill="#744828" stroke="${INK}" stroke-width="2.5"/>
  <rect x="180" y="66" width="10" height="90" fill="#744828" stroke="${INK}" stroke-width="2.5"/>
  <!-- Counter -->
  <rect x="24" y="114" width="172" height="44" rx="4" fill="#9c6a3c" stroke="${INK}" stroke-width="3"/>
  <rect x="20" y="106" width="180" height="12" rx="3" fill="#be8951" stroke="${INK}" stroke-width="2.8"/>
  <!-- Goods on counter -->
  <ellipse cx="58" cy="100" rx="12" ry="10" fill="#4f7c80" stroke="${INK}" stroke-width="2.2"/>
  <rect x="86" y="92" width="26" height="14" rx="3" fill="#efe0ba" stroke="${INK}" stroke-width="2.2"/>
  <circle cx="136" cy="99" r="10" fill="#c45937" stroke="${INK}" stroke-width="2.2"/>
  <rect x="156" y="90" width="18" height="16" rx="3" fill="#6b8e4e" stroke="${INK}" stroke-width="2.2"/>
  <!-- Striped Cloth Awning -->
  <path d="M12 72 L32 32 L188 32 L208 72 Z" fill="#d9c69e" stroke="${INK}" stroke-width="3.2" stroke-linejoin="round"/>
  <path d="M46 32 L36 72 L66 72 L72 32 Z" fill="#b84231" opacity="0.88"/>
  <path d="M98 32 L96 72 L124 72 L122 32 Z" fill="#b84231" opacity="0.88"/>
  <path d="M148 32 L154 72 L184 72 L174 32 Z" fill="#b84231" opacity="0.88"/>
  <path d="M12 72 Q26 84 40 72 Q54 84 68 72 Q82 84 96 72 Q110 84 124 72 Q138 84 152 72 Q166 84 180 72 Q194 84 208 72" fill="#e6d3ab" stroke="${INK}" stroke-width="2.5"/>
`);

// Ancient Locust Tree Trunk & Canopy (separate layers so players can walk UNDER canopy!)
writeSvg("props/ancient_tree_trunk.svg", 260, 260, `
  <ellipse cx="130" cy="238" rx="84" ry="18" fill="#2a1f14" opacity="0.28"/>
  <path d="M96 238 Q106 184 102 126 L154 126 Q150 184 166 238 Q132 246 96 238 Z" fill="#775336" stroke="${INK}" stroke-width="3.5"/>
  <path d="M108 232 Q118 190 116 144" fill="none" stroke="#533722" stroke-width="4" stroke-linecap="round"/>
  <path d="M144 232 Q136 188 138 148" fill="none" stroke="#533722" stroke-width="3.5" stroke-linecap="round"/>
  <!-- Red Prayer Ribbons tied to ancient tree -->
  <path d="M102 176 Q130 184 156 176" fill="none" stroke="#c83c2b" stroke-width="6"/>
  <path d="M148 178 L156 208" stroke="#c83c2b" stroke-width="5" stroke-linecap="round"/>
`);

writeSvg("props/ancient_tree_canopy.svg", 340, 220, `
  <g stroke="${INK}" stroke-width="3.2">
    <ellipse cx="100" cy="126" rx="76" ry="56" fill="#4f783e"/>
    <ellipse cx="238" cy="128" rx="78" ry="54" fill="#4b733b"/>
    <ellipse cx="170" cy="92" rx="98" ry="68" fill="#639049"/>
    <ellipse cx="136" cy="72" rx="64" ry="44" fill="#82ae58" stroke="none"/>
    <ellipse cx="212" cy="84" rx="58" ry="38" fill="#7aa652" stroke="none"/>
    <ellipse cx="168" cy="54" rx="48" ry="28" fill="#a2c76e" stroke="none" opacity="0.8"/>
  </g>
`);

// Pine Tree
writeSvg("props/pine_tree.svg", 160, 210, `
  <ellipse cx="80" cy="194" rx="46" ry="12" fill="#2a1f14" opacity="0.25"/>
  <rect x="68" y="138" width="24" height="58" rx="4" fill="#6e4a2e" stroke="${INK}" stroke-width="3"/>
  <polygon points="80,22 28,96 132,96" fill="#476e42" stroke="${INK}" stroke-width="3.2" stroke-linejoin="round"/>
  <polygon points="80,56 20,132 140,132" fill="#55824a" stroke="${INK}" stroke-width="3.2" stroke-linejoin="round"/>
  <polygon points="80,92 14,162 146,162" fill="#649354" stroke="${INK}" stroke-width="3.2" stroke-linejoin="round"/>
`);

// Village Wooden Archway (280x240)
writeSvg("props/wooden_archway.svg", 280, 240, `
  <rect x="34" y="84" width="20" height="146" fill="#7e4427" stroke="${INK}" stroke-width="3.2"/>
  <rect x="226" y="84" width="20" height="146" fill="#7e4427" stroke="${INK}" stroke-width="3.2"/>
  <rect x="24" y="216" width="40" height="16" rx="3" fill="#9a9181" stroke="${INK}" stroke-width="2.5"/>
  <rect x="216" y="216" width="40" height="16" rx="3" fill="#9a9181" stroke="${INK}" stroke-width="2.5"/>
  <rect x="26" y="86" width="228" height="22" fill="#8f4c2c" stroke="${INK}" stroke-width="3"/>
  <path d="M10 88 Q140 66 270 88 L244 40 Q140 28 36 40 Z" fill="#b34d34" stroke="${INK}" stroke-width="3.5" stroke-linejoin="round"/>
  <rect x="88" y="70" width="104" height="34" rx="4" fill="#472416" stroke="#e2ba62" stroke-width="2.8"/>
`);

// Interactive Stone Shrine Niche (hidden scroll spot)
writeSvg("props/shrine_niche.svg", 120, 130, `
  <ellipse cx="60" cy="116" rx="42" ry="10" fill="#2a1f14" opacity="0.25"/>
  <rect x="28" y="96" width="64" height="20" rx="3" fill="#8f897b" stroke="${INK}" stroke-width="2.8"/>
  <rect x="36" y="48" width="48" height="50" rx="4" fill="#a8a191" stroke="${INK}" stroke-width="2.8"/>
  <rect x="46" y="60" width="28" height="30" rx="12" fill="#484139" stroke="${INK}" stroke-width="2.2"/>
  <circle cx="60" cy="78" r="7" fill="#f0c869" opacity="0.85"/>
  <polygon points="20,52 60,22 100,52" fill="#777164" stroke="${INK}" stroke-width="3" stroke-linejoin="round"/>
`);

// Courier Signpost (Future Regions Indicator)
writeSvg("props/courier_signpost.svg", 150, 165, `
  <ellipse cx="75" cy="152" rx="36" ry="9" fill="#2b1e14" opacity="0.24"/>
  <rect x="68" y="34" width="14" height="120" rx="3" fill="#7d502d" stroke="${INK}" stroke-width="3"/>
  <polygon points="24,48 124,48 140,62 124,76 24,76" fill="#d9bd8a" stroke="${INK}" stroke-width="2.8"/>
  <polygon points="18,86 118,86 134,100 118,114 18,114" fill="#ceb07b" stroke="${INK}" stroke-width="2.8"/>
`);

// Grain Cart (Post-Victory Town Feedback Prop!)
writeSvg("props/grain_cart.svg", 220, 150, `
  <ellipse cx="110" cy="136" rx="92" ry="13" fill="#2a1f14" opacity="0.28"/>
  <!-- Grain Sacks -->
  <ellipse cx="78" cy="76" rx="30" ry="20" fill="#dfc48e" stroke="${INK}" stroke-width="2.8"/>
  <ellipse cx="122" cy="74" rx="32" ry="22" fill="#e8cf9c" stroke="${INK}" stroke-width="2.8"/>
  <ellipse cx="102" cy="58" rx="28" ry="18" fill="#edd6a6" stroke="${INK}" stroke-width="2.8"/>
  <!-- Wooden Cart Bed -->
  <rect x="34" y="82" width="134" height="32" rx="4" fill="#8b5932" stroke="${INK}" stroke-width="3"/>
  <line x1="168" y1="98" x2="210" y2="108" stroke="#754724" stroke-width="7" stroke-linecap="round"/>
  <!-- Wheels -->
  <circle cx="64" cy="118" r="22" fill="#6f4424" stroke="${INK}" stroke-width="3.2"/>
  <circle cx="64" cy="118" r="13" fill="#d3b98c" stroke="${INK}" stroke-width="2.5"/>
  <circle cx="138" cy="118" r="22" fill="#6f4424" stroke="${INK}" stroke-width="3.2"/>
  <circle cx="138" cy="118" r="13" fill="#d3b98c" stroke="${INK}" stroke-width="2.5"/>
  <!-- Red celebration ribbon -->
  <path d="M54 44 L148 44" stroke="#c93e2b" stroke-width="5"/>
  <circle cx="102" cy="44" r="7" fill="#e24a33" stroke="${INK}" stroke-width="2"/>
`);

// Village Well
writeSvg("props/village_well.svg", 130, 120, `
  <ellipse cx="65" cy="102" rx="46" ry="14" fill="#2a1f14" opacity="0.24"/>
  <ellipse cx="65" cy="86" rx="38" ry="18" fill="#8e8779" stroke="${INK}" stroke-width="3"/>
  <rect x="27" y="64" width="76" height="24" fill="#9e9788" stroke="${INK}" stroke-width="3"/>
  <ellipse cx="65" cy="64" rx="38" ry="16" fill="#b4ada0" stroke="${INK}" stroke-width="3"/>
  <ellipse cx="65" cy="64" rx="26" ry="10" fill="#46767a" stroke="${INK}" stroke-width="2.2"/>
  <rect x="30" y="24" width="8" height="44" fill="#774b2a" stroke="${INK}" stroke-width="2.2"/>
  <rect x="92" y="24" width="8" height="44" fill="#774b2a" stroke="${INK}" stroke-width="2.2"/>
  <polygon points="18,30 65,8 112,30" fill="#9c4832" stroke="${INK}" stroke-width="2.8"/>
`);

// Tavern Interior Props
writeSvg("props/tavern_table.svg", 170, 120, `
  <ellipse cx="85" cy="104" rx="68" ry="14" fill="#2a1d12" opacity="0.28"/>
  <rect x="38" y="62" width="12" height="40" fill="#633a1e" stroke="${INK}" stroke-width="2.5"/>
  <rect x="120" y="62" width="12" height="40" fill="#633a1e" stroke="${INK}" stroke-width="2.5"/>
  <polygon points="24,48 146,48 156,74 14,74" fill="#9b6236" stroke="${INK}" stroke-width="3"/>
  <rect x="14" y="74" width="142" height="10" fill="#734523" stroke="${INK}" stroke-width="2.5"/>
  <!-- Wine pot & bowls -->
  <ellipse cx="70" cy="52" rx="10" ry="12" fill="#c77543" stroke="${INK}" stroke-width="2.2"/>
  <ellipse cx="104" cy="56" rx="11" ry="6" fill="#e9dfc7" stroke="${INK}" stroke-width="2"/>
  <ellipse cx="122" cy="62" rx="8" ry="5" fill="#e9dfc7" stroke="${INK}" stroke-width="2"/>
`);

writeSvg("props/wine_jars.svg", 110, 110, `
  <ellipse cx="55" cy="96" rx="44" ry="10" fill="#2a1d12" opacity="0.26"/>
  <ellipse cx="38" cy="72" rx="22" ry="24" fill="#9c5433" stroke="${INK}" stroke-width="2.8"/>
  <rect x="28" y="44" width="20" height="8" rx="3" fill="#c73f2d" stroke="${INK}" stroke-width="2"/>
  <ellipse cx="74" cy="76" rx="20" ry="22" fill="#b4673c" stroke="${INK}" stroke-width="2.8"/>
  <rect x="65" y="50" width="18" height="8" rx="3" fill="#c73f2d" stroke="${INK}" stroke-width="2"/>
`);

// Battlefield Obstacles
writeSvg("props/boulder_tile.svg", 110, 95, `
  <ellipse cx="55" cy="80" rx="42" ry="12" fill="#261c12" opacity="0.32"/>
  <path d="M18 76 Q14 42 42 28 Q68 18 90 42 Q98 66 84 78 Q50 86 18 76 Z" fill="#8b8577" stroke="${INK}" stroke-width="3.2"/>
  <path d="M28 46 Q48 30 72 44 Q60 58 34 58 Z" fill="#ada797" opacity="0.7"/>
  <path d="M22 72 Q36 62 46 76" fill="#5e7f47" stroke="${INK}" stroke-width="2"/>
`);

writeSvg("props/palisade_tile.svg", 110, 95, `
  <ellipse cx="55" cy="82" rx="44" ry="10" fill="#261c12" opacity="0.3"/>
  ${[22, 42, 62, 82].map((x, idx) => `<polygon points="${x},80 ${x},26 ${x+7},14 ${x+14},26 ${x+14},80" fill="${idx%2===0 ? '#8a5b34' : '#774c2a'}" stroke="${INK}" stroke-width="2.6"/>`).join("")}
  <rect x="16" y="42" width="82" height="10" rx="2" fill="#633c1f" stroke="${INK}" stroke-width="2.5"/>
  <rect x="16" y="64" width="82" height="10" rx="2" fill="#633c1f" stroke="${INK}" stroke-width="2.5"/>
`);

// ============================================================
// 3. HAND-PAINTED SCENE BACKGROUNDS
// ============================================================

// Huaiyin Town Ground (1600x960)
writeSvg("scenes/town_ground.svg", 1600, 960, `
  <rect width="1600" height="960" fill="url(#meadow)"/>
  <!-- Watercolor Lawn Patches -->
  <ellipse cx="260" cy="220" rx="240" ry="130" fill="#a2be74" opacity="0.45"/>
  <ellipse cx="1320" cy="240" rx="260" ry="140" fill="#9ab76c" opacity="0.45"/>
  <ellipse cx="280" cy="780" rx="280" ry="140" fill="#88a95d" opacity="0.4"/>
  <ellipse cx="1320" cy="760" rx="240" ry="130" fill="#97b468" opacity="0.45"/>
  <!-- Winding Jade Brook on Left-South -->
  <path d="M-40 620 Q180 600 320 680 Q440 760 400 980 L230 980 Q270 790 180 730 Q90 690 -40 710 Z" fill="url(#brook)" stroke="#5c7d6e" stroke-width="4"/>
  <path d="M20 660 Q140 648 250 704" fill="none" stroke="#c8e8e2" stroke-width="4" opacity="0.55" stroke-linecap="round"/>
  <path d="M280 780 Q320 840 310 920" fill="none" stroke="#c8e8e2" stroke-width="4" opacity="0.55" stroke-linecap="round"/>
  <!-- Main Sunlit Dirt & Flagstone Crossroads -->
  <path d="M0 490 Q420 470 800 500 Q1200 530 1600 495 L1600 620 Q1200 650 800 625 Q420 605 0 620 Z" fill="url(#roadDirt)" stroke="#b39365" stroke-width="3"/>
  <!-- South Road to Gudu Battlefield -->
  <path d="M720 580 L895 580 L930 960 L685 960 Z" fill="url(#roadDirt)" stroke="#b39365" stroke-width="3"/>
  <!-- Central Tavern Cobblestone Plaza -->
  <ellipse cx="810" cy="520" rx="270" ry="125" fill="#d9c69e" stroke="#a9926c" stroke-width="3"/>
  ${Array.from({length: 18}, (_, i) => {
    const a = (i / 18) * Math.PI * 2;
    const x = 810 + Math.cos(a) * 190;
    const y = 520 + Math.sin(a) * 82;
    return `<ellipse cx="${x.toFixed(0)}" cy="${y.toFixed(0)}" rx="26" ry="14" fill="#cbb78f" stroke="#9d8864" stroke-width="1.6" opacity="0.7"/>`;
  }).join("")}
  <!-- Wooden Footbridge over Brook -->
  <g>
    <rect x="215" y="610" width="142" height="72" rx="6" fill="#9c6a3e" stroke="${INK}" stroke-width="3.2" transform="rotate(-14 286 646)"/>
    ${[0,1,2,3,4,5].map(i => `<line x1="${230+i*22}" y1="608" x2="${246+i*22}" y2="676" stroke="${INK}" stroke-width="2" opacity="0.45"/>`).join("")}
  </g>
  <!-- Scattered Hand-Drawn Grass Tufts & Wildflowers -->
  ${[[140,360],[310,410],[520,390],[1120,380],[1410,410],[1210,720],[520,760],[1080,820],[1460,690]].map(([x,y]) => `
    <g stroke="#4f743b" stroke-width="2.5" stroke-linecap="round" fill="none">
      <path d="M${x} ${y} Q${x-6} ${y-14} ${x-10} ${y-18}"/>
      <path d="M${x} ${y} Q${x+1} ${y-16} ${x+2} ${y-22}"/>
      <path d="M${x} ${y} Q${x+8} ${y-14} ${x+12} ${y-16}"/>
      <circle cx="${x+8}" cy="${y-18}" r="3" fill="#f0d163" stroke="none"/>
    </g>`).join("")}
  <!-- South Exit Stone Pad -->
  <ellipse cx="808" cy="915" rx="108" ry="26" fill="#b9965f" opacity="0.65"/>
`, `
  <linearGradient id="meadow" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0%" stop-color="#8eb063"/>
    <stop offset="50%" stop-color="#9cb96e"/>
    <stop offset="100%" stop-color="#83a458"/>
  </linearGradient>
  <linearGradient id="roadDirt" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0%" stop-color="#dec395"/>
    <stop offset="100%" stop-color="#caa773"/>
  </linearGradient>
  <linearGradient id="brook" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0%" stop-color="#589396"/>
    <stop offset="100%" stop-color="#3c6f75"/>
  </linearGradient>
`);

// Tavern Interior Background (1280x720) — Cutaway Oblique Wooden Inn
writeSvg("scenes/tavern_interior_bg.svg", 1280, 720, `
  <!-- Deep Warm Timber Shadow Outer Frame -->
  <rect width="1280" height="720" fill="#23170f"/>
  <!-- Oblique Floorboard Hall -->
  <polygon points="140,250 1140,250 1220,650 60,650" fill="url(#floorWood)" stroke="${INK}" stroke-width="4"/>
  <!-- Perspective Floor Planks -->
  ${Array.from({length: 11}, (_, i) => {
    const xTop = 140 + i * 100;
    const xBot = 60 + i * 116;
    return `<line x1="${xTop}" y1="250" x2="${xBot}" y2="650" stroke="#5b3920" stroke-width="2" opacity="0.38"/>`;
  }).join("")}
  ${[310,380,460,550].map(y => `<line x1="90" y1="${y}" x2="1190" y2="${y}" stroke="#5b3920" stroke-width="1.5" opacity="0.28"/>`).join("")}
  <!-- Back Wall -->
  <rect x="140" y="68" width="1000" height="184" fill="#dfcca6" stroke="${INK}" stroke-width="4"/>
  <!-- Side Angled Walls -->
  <polygon points="60,120 140,68 140,252 60,650" fill="#b7966b" stroke="${INK}" stroke-width="4"/>
  <polygon points="1220,120 1140,68 1140,252 1220,650" fill="#ad8c61" stroke="${INK}" stroke-width="4"/>
  <!-- Timber Columns & Ceiling Beam -->
  <rect x="130" y="54" width="1020" height="24" fill="#6a3b1f" stroke="${INK}" stroke-width="3.5"/>
  <rect x="140" y="76" width="24" height="176" fill="#6a3b1f" stroke="${INK}" stroke-width="3"/>
  <rect x="440" y="76" width="22" height="176" fill="#6a3b1f" stroke="${INK}" stroke-width="3"/>
  <rect x="818" y="76" width="22" height="176" fill="#6a3b1f" stroke="${INK}" stroke-width="3"/>
  <rect x="1116" y="76" width="24" height="176" fill="#6a3b1f" stroke="${INK}" stroke-width="3"/>
  <!-- Back Center Ink Landscape Scroll Painting -->
  <rect x="526" y="96" width="228" height="122" fill="#f3e9d2" stroke="#6f4627" stroke-width="5"/>
  <path d="M532 198 Q580 140 624 172 Q676 120 748 198 Z" fill="#6f877f" opacity="0.7"/>
  <path d="M532 214 Q600 162 664 190 Q704 166 748 214 Z" fill="#4a5f59" opacity="0.8"/>
  <circle cx="710" cy="126" r="14" fill="#d96741" opacity="0.8"/>
  <!-- Left Lattice Window with Sunbeams -->
  <rect x="220" y="102" width="146" height="106" fill="#f4cf7a" stroke="${INK}" stroke-width="3.2"/>
  <line x1="293" y1="102" x2="293" y2="208" stroke="#6c3f20" stroke-width="3"/>
  <line x1="220" y1="155" x2="366" y2="155" stroke="#6c3f20" stroke-width="3"/>
  <polygon points="220,208 366,208 500,480 280,480" fill="#ffe69c" opacity="0.14"/>
  <!-- Right Wine Shelf Rack -->
  <rect x="876" y="96" width="206" height="146" fill="#7c4b29" stroke="${INK}" stroke-width="3"/>
  <line x1="876" y1="146" x2="1082" y2="146" stroke="${INK}" stroke-width="3"/>
  <line x1="876" y1="196" x2="1082" y2="196" stroke="${INK}" stroke-width="3"/>
  ${[904,946,988,1030,1062].map(x => `<ellipse cx="${x}" cy="130" rx="13" ry="15" fill="#b46036" stroke="${INK}" stroke-width="2"/><ellipse cx="${x}" cy="180" rx="13" ry="15" fill="#9c4e2a" stroke="${INK}" stroke-width="2"/>`).join("")}
  <!-- Tavern Counter on Right -->
  <polygon points="860,266 1096,266 1114,330 842,330" fill="#8b552e" stroke="${INK}" stroke-width="3.5"/>
  <rect x="842" y="330" width="272" height="44" fill="#6b3e1f" stroke="${INK}" stroke-width="3.5"/>
  <!-- Hanging Warm Lanterns -->
  <ellipse cx="452" cy="112" rx="18" ry="22" fill="#e14d31" stroke="${INK}" stroke-width="2.5"/>
  <ellipse cx="830" cy="112" rx="18" ry="22" fill="#e14d31" stroke="${INK}" stroke-width="2.5"/>
  <!-- Bottom Exit Threshold Mat -->
  <rect x="546" y="614" width="188" height="44" rx="6" fill="#683d22" stroke="#d9b25e" stroke-width="3"/>
`, `
  <linearGradient id="floorWood" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0%" stop-color="#b78452"/>
    <stop offset="100%" stop-color="#8c5c33"/>
  </linearGradient>
`);

// Gudu Battlefield Background (1280x720) — Autumn River Ford Clearing
writeSvg("scenes/battle_bg.svg", 1280, 720, `
  <!-- Warm Autumn Sky & Misty Distant Hills -->
  <rect width="1280" height="220" fill="url(#skyAutumn)"/>
  <path d="M0 164 Q220 96 460 144 Q720 82 980 138 Q1140 102 1280 140 L1280 210 L0 210 Z" fill="#8fa39b" opacity="0.65"/>
  <path d="M0 184 Q280 124 560 168 Q840 116 1120 162 L1280 150 L1280 220 L0 220 Z" fill="#6f8778" opacity="0.72"/>
  <!-- Jade River along North Edge -->
  <path d="M0 166 Q360 144 680 174 Q980 198 1280 162 L1280 264 Q940 286 640 256 Q320 228 0 256 Z" fill="url(#riverJade)"/>
  <path d="M120 206 Q260 198 400 212" fill="none" stroke="#d7f0eb" stroke-width="3" opacity="0.5"/>
  <path d="M740 224 Q900 236 1060 218" fill="none" stroke="#d7f0eb" stroke-width="3" opacity="0.5"/>
  <!-- Sandy Riverbank & Sunlit Battle Clearing -->
  <rect x="0" y="238" width="1280" height="482" fill="url(#clearing)"/>
  <!-- Organic Riverbank Edge -->
  <path d="M0 248 Q340 222 660 254 Q960 280 1280 244 L1280 278 Q960 314 660 286 Q340 254 0 282 Z" fill="#d3be94"/>
  <!-- Worn Wooden Pier Posts on Upper Left -->
  ${[120,164,208].map(x => `<rect x="${x}" y="196" width="14" height="54" rx="3" fill="#774e2d" stroke="${INK}" stroke-width="2.5"/>`).join("")}
  <rect x="108" y="210" width="124" height="12" rx="3" fill="#9a6b40" stroke="${INK}" stroke-width="2.5"/>
  <!-- Captured Grain Sacks Near Top-Right Bank -->
  <ellipse cx="1070" cy="242" rx="32" ry="18" fill="#dfc48e" stroke="${INK}" stroke-width="2.6"/>
  <ellipse cx="1124" cy="248" rx="34" ry="18" fill="#e8cf9c" stroke="${INK}" stroke-width="2.6"/>
  <ellipse cx="1096" cy="226" rx="28" ry="16" fill="#edd6a6" stroke="${INK}" stroke-width="2.6"/>
  <!-- Framing Hand-Painted Autumn Trees & Reeds -->
  <g stroke="${INK}" stroke-width="2.8">
    <!-- Left Autumn Maple Tree -->
    <path d="M26 425 L34 345 L50 345 L58 425 Z" fill="#6b4428"/>
    <ellipse cx="22" cy="336" rx="46" ry="34" fill="#a84928"/>
    <ellipse cx="58" cy="342" rx="44" ry="30" fill="#b95c2e"/>
    <ellipse cx="40" cy="306" rx="50" ry="34" fill="#d17734"/>
    <ellipse cx="32" cy="296" rx="28" ry="18" fill="#e59b47" stroke="none" opacity="0.8"/>
    <!-- Right Golden-Autumn Tree -->
    <path d="M1226 445 L1234 365 L1250 365 L1258 445 Z" fill="#6b4428"/>
    <ellipse cx="1216" cy="362" rx="46" ry="32" fill="#9c5b28"/>
    <ellipse cx="1256" cy="366" rx="48" ry="34" fill="#b4712d"/>
    <ellipse cx="1238" cy="328" rx="52" ry="34" fill="#cf8f37"/>
    <ellipse cx="1232" cy="316" rx="28" ry="18" fill="#e8b652" stroke="none" opacity="0.8"/>
  </g>
  <!-- Riverbank Reeds & Grass Strokes -->
  ${[[290,262],[480,256],[720,268],[930,264],[145,512],[1135,518]].map(([x,y]) => `
    <g stroke="#56733b" stroke-width="2.4" stroke-linecap="round" fill="none">
      <path d="M${x} ${y} Q${x-6} ${y-16} ${x-10} ${y-22}"/>
      <path d="M${x} ${y} Q${x+2} ${y-18} ${x+4} ${y-26}"/>
      <path d="M${x} ${y} Q${x+9} ${y-14} ${x+14} ${y-18}"/>
    </g>`).join("")}
`, `
  <linearGradient id="skyAutumn" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0%" stop-color="#d8c8a4"/>
    <stop offset="100%" stop-color="#efe3c8"/>
  </linearGradient>
  <linearGradient id="riverJade" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0%" stop-color="#5a9091"/>
    <stop offset="100%" stop-color="#3f6f74"/>
  </linearGradient>
  <linearGradient id="clearing" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0%" stop-color="#c4b383"/>
    <stop offset="55%" stop-color="#b4a774"/>
    <stop offset="100%" stop-color="#8ea062"/>
  </linearGradient>
`);

// Title Screen Backdrop (1280x720)
writeSvg("scenes/title_bg.svg", 1280, 720, `
  <rect width="1280" height="720" fill="url(#titleSky)"/>
  <!-- Golden Sun & Bronze Armillary Sphere Motif -->
  <circle cx="920" cy="240" r="140" fill="#f7d688" opacity="0.32"/>
  <circle cx="920" cy="240" r="118" fill="none" stroke="#c89b49" stroke-width="3.5" opacity="0.65"/>
  <ellipse cx="920" cy="240" rx="136" ry="48" fill="none" stroke="#c89b49" stroke-width="3" opacity="0.6" transform="rotate(-24 920 240)"/>
  <ellipse cx="920" cy="240" rx="136" ry="48" fill="none" stroke="#c89b49" stroke-width="3" opacity="0.6" transform="rotate(24 920 240)"/>
  <circle cx="920" cy="240" r="16" fill="#d9a64c" opacity="0.75"/>
  <!-- Layered Ink Mountains -->
  <path d="M0 440 Q180 280 390 360 Q620 220 880 350 Q1080 260 1280 340 L1280 720 L0 720 Z" fill="#6f847c" opacity="0.65"/>
  <path d="M0 520 Q240 370 490 450 Q760 320 1040 440 Q1180 390 1280 430 L1280 720 L0 720 Z" fill="#4c615b" opacity="0.78"/>
  <path d="M0 610 Q320 510 680 570 Q980 515 1280 580 L1280 720 L0 720 Z" fill="#323d35"/>
  <!-- Misty Clouds -->
  <ellipse cx="320" cy="440" rx="260" ry="38" fill="#f5ead2" opacity="0.38"/>
  <ellipse cx="980" cy="470" rx="280" ry="42" fill="#f5ead2" opacity="0.32"/>
  <!-- Riverside Town Roofline Silhouette -->
  <path d="M840 575 L880 540 L940 540 L975 575 Z" fill="#231c16"/>
  <path d="M980 580 L1010 555 L1065 555 L1095 580 Z" fill="#231c16"/>
`, `
  <linearGradient id="titleSky" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0%" stop-color="#f2dfb8"/>
    <stop offset="55%" stop-color="#e3caa0"/>
    <stop offset="100%" stop-color="#b49c7c"/>
  </linearGradient>
`);

console.log("Generated all handcrafted SVG art assets successfully!");
