"""Prompts for regenerating the named body-weapon sounds with an AI sound-effect generator.

The user rejected the synthesised versions (too "AI-synth"). Each entry is the length to
request and an English prompt that describes real, physical sound sources. Shown on the
listening page next to each sound and written to docs/SFX_AI_PROMPTS.md.
"""

# key: (seconds, prompt). FLAGGED = the ones the user called out as not working.
PROMPTS = {
    "body_salvo": (0.8, "Four small rockets launching in quick succession from a rooftop launcher. Each has a sharp hatch pop and a short ignition hiss, about 80 ms apart, followed by a rising whoosh as they climb away. Close, dry, realistic, no music."),
    "body_tide": (1.0, "A deep ocean surge being pulled backward: heavy water swelling and then draining away, like a huge wave sucked back off a shore, with a low rumbling undertow. Realistic, no voices, no music."),
    "body_kessler": (0.9, "A cloud of sharp metal debris spinning fast in a circle: dense rattling metal shards and small clinks whirling around the listener, gritty and metallic. Realistic, no music."),
    "body_induction": (0.9, "A heavy metal spike falling from the sky with a short descending whistle, slamming into the ground with a hard metallic thud, followed by a crackling electrical surge and a brief buzz as nearby machines short out. Realistic, no music."),
    "body_flare": (1.0, "A huge burst of fire erupting and arcing away overhead: a deep roaring flame whoosh with crackling, powerful and hot, fading as it flies off. Realistic, no music."),
    "body_crystal": (0.7, "Ice crystals rapidly growing over a metal surface: a sharp ice crack followed by quick crunchy creaking and tiny glassy ticks as the ice spreads. Cold, brittle, close-up, realistic."),
    "body_crystal_burst": (0.6, "A cluster of ice crystals shattering: a bright, glassy ice burst with shards scattering outward, crisp and short, with a small natural room tail. Realistic."),
    "body_vortex": (1.2, "A violent storm gust swirling in a circle: howling wind rotating around the listener in stereo, with a low thunder-like rumble underneath. Dark, heavy, realistic, no music."),
    "body_bola": (0.8, "Two heavy stone weights tied together, whirling through the air like a bola: a doubled swooshing rotation passing fast, ending in one heavy dull impact. Realistic, no music."),
    "body_record": (1.0, "A metal disc spinning through the air like a thrown boomerang: a whirring hum that flies away and comes back past the listener, with a faint bright metallic ring. Realistic, no music."),
    "body_magnify": (0.9, "A large glass lens being brought into focus: a soft glass resonance like a wet finger on a wine glass rim, swelling and sharpening into one clear crystal ping. Delicate, clean, real glass, no music."),
    "body_trisolar": (1.3, "Three large fireballs orbiting around each other: deep roaring flame whooshes circling the stereo field, overlapping and chaotic, ending with one fireball flung away into the distance. Realistic, no music."),
    "body_hound": (0.8, "A small, fast projectile leaping between targets: five quick sharp whip-like swishes in a row, each ending in a tiny solid hit, getting slightly faster. Snappy and physical, not electronic, no music."),
    "body_loom": (1.9, "A large rope net thrown over an area and then yanked shut: a flurry of rope whips as it spreads, taut cords creaking and stretching, then one hard cinch as it is pulled tight. Realistic, no music."),
    "body_pulsetrain": (0.8, "Eight short rhythmic clicks in strict tempo, about 70 ms apart, like a radio telescope recording of a pulsar: dry pulses with a faint radio static texture. No music, no melody."),
    "body_infall": (1.2, "Many objects rushing in from every direction and colliding at the center: a reverse-swelling whoosh that builds for 0.7 seconds, then one deep heavy impact with scattering debris. Cinematic and powerful, no music."),
    "body_darkmine": (0.8, "Something heavy placed quietly into deep water: a muffled, low underwater thump and a soft dark pulse, very subtle and ominous, almost inaudible. Realistic, no music."),
    "body_wall": (1.0, "A massive stone wall rising out of the ground: heavy grinding rock and rumbling earth, ending with a solid deep thud as it locks into place. Realistic, no music."),
    "body_quasar": (1.0, "A whirlpool of hot gas spinning up faster and faster: a rising, whirring roar like a jet turbine spooling up, mixed with swirling wind, building tension. Realistic, no music."),
    "body_quasar_jet": (0.7, "Twin jets of fire blasting out in opposite directions: a violent rocket-engine burst with a deep boom, short and powerful. Realistic, no music."),
    "body_chrono": (1.3, "A large mechanical clock winding down: loud clock ticks getting slower and slower, gears straining, the final tick stretched and heavy. Real clockwork, no music."),
    "body_chrono_snap": (0.7, "Time snapping back: a short reversed whoosh sucking inward, then a sharp, heavy clockwork snap and a fast spring-release ratchet. Realistic, no music."),
    "body_ghost": (0.8, "A machine's control system being hijacked: a short burst of radio static and a garbled, distorted transmission, then an engine forced into reverse with a grinding whine. No music."),
    "body_goo": (1.0, "Acid eating through metal: a fizzing, bubbling chemical sizzle with tiny crackles of corroding metal, wet and creepy. Realistic, no music."),
}

FLAGGED = {"body_magnify", "body_hound", "body_loom", "body_infall", "body_darkmine", "body_wall", "body_quasar", "body_chrono", "body_chrono_snap"}
