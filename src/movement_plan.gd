extends RefCounted

const IDEAS := ["Custom movement", "Standing idle", "Walking", "Running", "Jumping", "Falling", "Landing", "Turning", "Sitting", "Standing up", "Attacking", "Taking damage", "Casting a spell", "Flying", "Swimming", "Opening and closing", "Rotating", "Glowing"]
const WALK := [
	"Left foot makes forward contact. Right arm comes forward.",
	"Weight settles onto the left foot as the right foot pushes off.",
	"Right foot passes the left supporting leg. The arms pass each other.",
	"Right leg reaches out as the body rises toward contact.",
	"Right foot makes forward contact. Left arm comes forward.",
	"Weight settles onto the right foot as the left foot pushes off.",
	"Left foot passes the right supporting leg. The arms pass each other.",
	"Left leg reaches toward the opening contact pose. Continue directly into the first picture.",
]
const STAGES := {
	1: ["Relaxed resting stance", "Breathe in gently", "Settle back into the starting stance"],
	3: ["Left-foot strike and right arm forward", "Push off into a brief airborne phase", "Right-foot strike and left arm forward", "Push off again toward the starting stride"],
	4: ["Anticipation and crouch", "Push off", "Rise and reach the highest point", "Descend", "Land and recover"],
	5: ["Begin falling", "Accelerate with a clear downward path", "Brace for impact or exit the view"],
	6: ["Approach the ground", "Make contact", "Absorb the landing", "Recover balance"],
	7: ["Starting view", "Turn through an intermediate view", "Reach the intended new view", "Settle"],
	8: ["Stand", "Lower the body", "Reach the seat", "Settle into the seated pose"],
	9: ["Sit", "Lean and prepare", "Push upright", "Stand and settle"],
	10: ["Ready stance", "Wind up", "Perform the strike", "Follow through", "Recover"],
	11: ["Ready stance", "Reaction to impact", "Recoil or stumble", "Recover or settle"],
	12: ["Gather or prepare", "Build the effect", "Release it", "Let the effect fade and return to ready"],
	13: ["First downstroke", "Glide or lift", "Upstroke", "Return smoothly to the downstroke"],
	14: ["Begin the stroke", "Push through the water", "Glide", "Recover into the next stroke"],
	15: ["Closed position", "Begin opening", "Reach the open position", "Close smoothly"],
	16: ["Starting angle", "Quarter turn", "Half turn", "Three-quarter turn", "Continue into the starting angle"],
	17: ["Resting brightness", "Brighten", "Peak", "Fade smoothly toward the resting brightness"],
}
const PLAY_ONCE := [4, 5, 6, 7, 8, 9, 10, 11, 12]
const PRESERVE := ["Face", "Hair and beard", "Body proportions and scale", "Skin colors", "Clothing and armor", "Equipment and its side", "Palette", "Outlines", "Shading", "Viewing direction"]


static func stages(index: int, count: int) -> String:
	if index == 2:
		if count < 8:
			return "\n".join(["Left-foot forward contact with right arm forward", "Left-foot weight transfer as the right leg passes", "Right-foot forward contact with left arm forward", "Right-foot weight transfer as the left leg passes and leads into the first picture"])
		return "\n".join(WALK)
	return "\n".join(STAGES.get(index, []))


static func instructions(stages_text: String, looping: bool, traveling: bool) -> String:
	var parts := PackedStringArray()
	parts.append("Use distinct pictures and make the last-to-first transition continuous. Do not duplicate the first picture at the end." if looping else "Show a clear beginning and ending for a movement intended to play once.")
	parts.append("Let the subject travel in the stated direction." if traveling else "Use a consistent position within the drawing. Keep deliberate vertical motion, such as jumps or flight.")
	if not stages_text.strip_edges().is_empty():
		parts.append("Fit these ordered movement stages across the requested pictures. Adapt the motion to the subject's anatomy and chosen view:\n" + stages_text.strip_edges())
	return "\n".join(parts)
