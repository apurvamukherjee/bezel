import { corners } from "./corners.js";
import { film } from "./film.js";
import { follow } from "./follow.js";
import { nothing } from "./nothing.js";
import { release } from "./release.js";
import { snap } from "./snap.js";
import { stage } from "./stage.js";

for (const start of [stage, follow, corners, snap, nothing, film, release]) start();
