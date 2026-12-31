"""What a speed skating session holds next to the drills: sprints, leading and
pacing, and games. One lap here is a 200 metre track.

The kinds of sets follow Bill Begg and Tony Muse on Inline Planet
(11/12/begg-training-for-young-skaters, 11/05/five-great-workouts). The amounts
are smaller, because these sessions are for basic skaters."""

# level: sets, what one set is, about how many seconds it takes, rest
SETS = {
    "halflap": {
        "kind": "sprint", "name": "Half-lap sprints", "show": "stride",
        "dose": {"beginner": (4, "half a lap", 22, "90 seconds"), "intermediate": (6, "half a lap", 17, "90 seconds"), "advanced": (8, "half a lap", 13, "90 seconds")},
        "setup": "Roll up to the line, then go. One group of 3 or 4 skaters at a time. The way back is slow, on the outside of the track.",
        "say": ["Roll in, then go", "Low from the first push", "Through the line"],
        "watch": [("Speed", "Still full at the finish line."), ("Hips", "Stay low when it gets hard."), ("Arms", "Swing in time with the legs.")],
        "fix": [("They stand up halfway", "Shorten the sprint and keep it low."), ("They start too close together", "Send them one second apart.")],
        "easier": "Two sprints less, or a quarter lap.", "harder": "One sprint more, or start from standing still.",
    },
    "onelap": {
        "kind": "sprint", "name": "One-lap sprints", "show": "crossover",
        "dose": {"beginner": (3, "1 lap", 48, "2 minutes"), "intermediate": (4, "1 lap", 34, "3 minutes"), "advanced": (6, "1 lap", 27, "3 minutes")},
        "setup": "Rolling start. Groups of 3 or 4. The others skate slowly on the outside or drink.",
        "say": ["Fast into the corner", "Keep pushing in the corner", "Finish low"],
        "watch": [("Corner", "They keep stepping, they do not roll through it."), ("Second straight", "The strokes stay long."), ("Finish", "Nobody stops pushing before the line.")],
        "fix": [("They roll through the corner", "Ask for three pushes in every corner."), ("The last half gets slow", "Start at 90 percent, not at 100.")],
        "easier": "One sprint less, or more rest.", "harder": "Time every lap. All of them within one second.",
    },
    "twolap": {
        "kind": "sprint", "name": "Two-lap sprints", "show": "stride",
        "dose": {"beginner": (2, "2 laps", 100, "3 minutes"), "intermediate": (3, "2 laps", 70, "3 minutes"), "advanced": (4, "2 laps", 56, "4 minutes")},
        "setup": "Rolling start. The first lap is fast, the second one is as fast as the first.",
        "say": ["Same speed on lap two", "Breathe on the straight", "Stay down"],
        "watch": [("Pace", "The second lap is not much slower than the first."), ("Back", "Stays low when the legs burn."), ("Push", "To the side, also when tired.")],
        "fix": [("The first lap is far too fast", "Skate it once behind the coach."), ("They come up on lap two", "Stop the set. Low and slower is better than high and fast.")],
        "easier": "One sprint less.", "harder": "The second lap has to be the faster one.",
    },
    "leader": {
        "kind": "pace", "name": "Follow the leader in a line", "show": "glide",
        "dose": {"beginner": (2, "4 minutes", 240, "2 minutes"), "intermediate": (3, "5 minutes", 300, "2 minutes"), "advanced": (3, "8 minutes", 480, "2 minutes")},
        "setup": "Lines of 4 to 6 skaters, one arm's length apart. The leader sets the pace for one lap, then moves out, slows down and joins at the back.",
        "say": ["Same pace, no jumps", "Same leg as the one in front", "Leader out, slow, to the back"],
        "watch": [("Gap", "One arm's length, also in the corner."), ("Rhythm", "Everybody pushes with the same leg."), ("Change", "The new leader does not speed up.")],
        "fix": [("The line breaks", "The leader is too fast. Slow the front down."), ("They look at the skates in front", "Eyes on the back of the skater in front.")],
        "easier": "Lines of 3 with two arm's lengths between them.", "harder": "The leader changes every half lap.",
    },
    "steady": {
        "kind": "pace", "name": "Long steady skate", "show": "stride", "fill": {"beginner": 8, "intermediate": 15, "advanced": 25},
        "setup": "One pace from the first lap to the last. They can still speak in short sentences. Call out the time every few laps.",
        "say": ["Same pace every lap", "Long pushes, quiet body", "Drink before and after"],
        "watch": [("Laps", "Every lap takes about the same time."), ("Position", "Still low in the last minutes."), ("Breathing", "Hard, but they can speak.")],
        "fix": [("They start too fast", "The coach leads the first two laps."), ("The form goes", "One easy lap, then back into the pace.")],
        "easier": "Two halves with 2 minutes of rest.", "harder": "The last two laps are faster.",
    },
    "faster": {
        "kind": "pace", "name": "Every lap a little faster", "show": "crossover",
        "dose": {"beginner": (2, "3 laps", 160, "2 minutes"), "intermediate": (3, "4 laps", 145, "3 minutes"), "advanced": (4, "5 laps", 150, "3 minutes")},
        "setup": "The first lap is easy. Every lap is a little faster, and the last one is fast but not all out. Call out the lap times.",
        "say": ["Start slow", "A little more", "Now the fast one"],
        "watch": [("First lap", "Easy enough to speed up from."), ("Speed", "Comes from longer pushes, not from quicker feet."), ("Last lap", "The fastest one.")],
        "fix": [("They start too fast", "Tell them the time for lap one."), ("The last lap is slower", "One lap less in every set.")],
        "easier": "One lap less in every set.", "harder": "They guess their lap time before you call it.",
    },
}

GAMES = {
    "dogbone": ("Dog and the bone", 8, "shift",
                "Two teams on two lines, 15 metres apart. Every skater has a number. The bone, a cone or a glove, lies in the middle. Call a number: both skaters race to the bone, and the one who takes it has to get home before the other one touches them.",
                "Brake before the bone. Look up. Call two numbers at once for more fun", "Nobody dives for the bone. Touch with one hand, no pushing."),
    "lights": ("Red light, green light", 7, "ready",
               "All skaters on one line, the coach at the other end. Green: skate. Yellow: skate low and slow. Red: stop within two metres. Whoever still rolls goes back to the start.",
               "Low to stop. Eyes on the coach. Quick first steps on green", "Two metres between the skaters."),
    "relay": ("Lap relay", 9, "rightpush",
              "Teams of 3 or 4. Everybody skates one lap and touches the next one's hand. The next skater is already rolling. Mix fast and slow skaters in every team.",
              "Roll before the touch. Touch the hand, do not push. Cheer for your team", "The one who has finished moves to the outside."),
    "mud": ("Stuck in the mud", 8, "balance",
            "Two skaters catch. Whoever is touched stands still in the skating position with one arm out. A free skater sets them free by touching that hand. Change the catchers every 2 minutes.",
            "Change direction. Low and quick. Set your friends free", "Mark the area with cones. Touch, never push or hold."),
    "sharks": ("Sharks and fish", 8, "snake",
               "One or two sharks in the middle, the fish on one side. On the call all fish skate to the other side. Whoever is touched becomes a shark too. The last fish wins.",
               "Look for the gap. Change speed. Stay on your feet", "A wide area without walls close by."),
    "collect": ("Collect the cones", 8, "duckwalk",
              "Put 20 cones in the middle and one team in every corner. One skater of each team goes at a time and brings back one cone. When the middle is empty, count.",
              "Quick start. Bend the knees to pick it up. Hands off other people's cones", "One skater per team on the way, and they come back on the outside."),
}
