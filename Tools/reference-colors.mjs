// Writes tests/reference_colors.lua from Google's own library.
// node Tools/reference-colors.mjs <folder of material-color-utilities> > tests/reference_colors.lua
// Needs Node 22.15 or newer.
import { registerHooks, stripTypeScriptTypes } from "node:module";
import { existsSync, readFileSync } from "node:fs";
import { fileURLToPath, pathToFileURL } from "node:url";
import { resolve } from "node:path";

registerHooks({
	resolve(specifier, context, next) {
		if (specifier.startsWith(".") && specifier.endsWith(".js")) {
			const url = new URL(specifier.replace(/\.js$/, ".ts"), context.parentURL);
			if (existsSync(fileURLToPath(url))) return { url: url.href, shortCircuit: true };
		}
		return next(specifier, context);
	},
	// Node keeps imports of names that are only types, so those are marked as types first.
	load(url, context, next) {
		if (!url.endsWith(".ts")) return next(url, context);
		const source = readFileSync(fileURLToPath(url), "utf8").replace(/import\s*\{([^}]*)\}\s*from\s*'([^']+)'/g, (all, names, from) => {
			const target = readFileSync(fileURLToPath(new URL(from.replace(/\.js$/, ".ts"), url)), "utf8");
			const marked = names.split(",").map((n) => n.trim()).filter(Boolean).map((n) =>
				new RegExp(`export\\s+(declare\\s+)?(type|interface)\\s+${n.split(/\s+as\s+/)[0]}\\b`).test(target) ? `type ${n}` : n);
			return `import {${marked.join(", ")}} from '${from}'`;
		});
		return { format: "module", source: stripTypeScriptTypes(source, { mode: "transform" }), shortCircuit: true };
	},
});

const root = resolve(process.argv[2], "typescript");
const load = (file) => import(pathToFileURL(resolve(root, file)).href);
// These files import each other in a circle; starting here is the order that works.
await load("dynamiccolor/dynamic_scheme.ts");
const { Hct } = await load("hct/hct.ts");
const { SchemeTonalSpot } = await load("scheme/scheme_tonal_spot.ts");
const { SchemeNeutral } = await load("scheme/scheme_neutral.ts");

const roles = ["primary", "onPrimary", "primaryContainer", "onPrimaryContainer", "secondary", "onSecondary", "secondaryContainer",
	"onSecondaryContainer", "tertiary", "onTertiary", "tertiaryContainer", "onTertiaryContainer", "error", "onError", "errorContainer",
	"onErrorContainer", "surface", "surfaceDim", "surfaceBright", "surfaceContainerLowest", "surfaceContainerLow", "surfaceContainer",
	"surfaceContainerHigh", "surfaceContainerHighest", "onSurface", "onSurfaceVariant", "outline", "outlineVariant", "inverseSurface",
	"inverseOnSurface", "inversePrimary"];
// Nine class colors, then seeds at the edges: very dark, saturated, grey.
const seeds = ["C69B6D", "F48CBA", "AAD372", "FFF468", "FFFFFF", "0070DD", "3FC7EB", "8788EE", "FF7C0A", "010101", "0000FF", "00FF00", "808080"];
const hex = (argb) => (argb & 0xffffff).toString(16).padStart(6, "0").toUpperCase();

console.log("-- Made by Tools/reference-colors.mjs from Google's material-color-utilities. Do not edit.\nreturn {");
for (const seed of seeds) {
	const hct = Hct.fromInt((0xff000000 | parseInt(seed, 16)) >>> 0);
	const Scheme = hct.chroma < 8 ? SchemeNeutral : SchemeTonalSpot;
	for (const dark of [false, true]) {
		const scheme = new Scheme(hct, dark, 0, "2021");
		console.log(`\t{ seed = "#${seed}", dark = ${dark}, hue = ${hct.hue}, chroma = ${hct.chroma}, tone = ${hct.tone}, ${roles.map((r) => `${r} = "#${hex(scheme[r])}"`).join(", ")} },`);
	}
}
console.log("}");
