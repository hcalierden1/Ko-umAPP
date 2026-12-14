/// Gym exercise library. Names use the English terms common in Turkish gyms,
/// with a Turkish hint where it helps.
library;

enum Muscle {
  chest('Göğüs'),
  back('Sırt'),
  shoulders('Omuz'),
  biceps('Biceps'),
  triceps('Triceps'),
  quads('Bacak (ön)'),
  hamstrings('Arka bacak & kalça'),
  calves('Baldır'),
  core('Karın & core'),
  forearms('Ön kol'),
  fullBody('Tüm vücut');

  final String label;
  const Muscle(this.label);
}

enum Equipment {
  barbell('Halter'),
  dumbbell('Dambıl'),
  machine('Makine'),
  cable('Kablo'),
  smith('Smith'),
  bodyweight('Vücut ağırlığı'),
  kettlebell('Kettlebell'),
  ezBar('EZ bar'),
  other('Diğer');

  final String label;
  const Equipment(this.label);
}

class Exercise {
  final String id;
  final String name;
  final Muscle muscle;
  final Equipment equipment;

  /// Reps are seconds (plank, dead hang…).
  final bool timed;
  final bool custom;

  const Exercise(
    this.id,
    this.name,
    this.muscle,
    this.equipment, {
    this.timed = false,
    this.custom = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'muscle': muscle.name,
    'equipment': equipment.name,
    'timed': timed,
  };

  factory Exercise.fromJson(Map<String, dynamic> j) => Exercise(
    j['id'] as String,
    j['name'] as String,
    Muscle.values.byName(j['muscle'] as String),
    Equipment.values.byName(j['equipment'] as String),
    timed: (j['timed'] as bool?) ?? false,
    custom: true,
  );
}

const _c = Muscle.chest,
    _b = Muscle.back,
    _s = Muscle.shoulders,
    _bi = Muscle.biceps,
    _t = Muscle.triceps,
    _q = Muscle.quads,
    _h = Muscle.hamstrings,
    _ca = Muscle.calves,
    _co = Muscle.core,
    _f = Muscle.forearms,
    _fb = Muscle.fullBody;
const _bb = Equipment.barbell,
    _db = Equipment.dumbbell,
    _m = Equipment.machine,
    _cb = Equipment.cable,
    _sm = Equipment.smith,
    _bw = Equipment.bodyweight,
    _kb = Equipment.kettlebell,
    _ez = Equipment.ezBar,
    _o = Equipment.other;

const exerciseLibrary = <Exercise>[
  // ---- Göğüs ----
  Exercise('bench_press', 'Bench Press', _c, _bb),
  Exercise('incline_bench', 'Incline Bench Press', _c, _bb),
  Exercise('decline_bench', 'Decline Bench Press', _c, _bb),
  Exercise('db_bench', 'Dumbbell Bench Press', _c, _db),
  Exercise('incline_db_press', 'Incline Dumbbell Press', _c, _db),
  Exercise('decline_db_press', 'Decline Dumbbell Press', _c, _db),
  Exercise('chest_press', 'Chest Press', _c, _m),
  Exercise('incline_chest_press', 'Incline Chest Press', _c, _m),
  Exercise('hammer_chest_press', 'Hammer Strength Chest Press', _c, _m),
  Exercise('smith_bench', 'Smith Bench Press', _c, _sm),
  Exercise('smith_incline', 'Smith Incline Press', _c, _sm),
  Exercise('db_fly', 'Dumbbell Fly', _c, _db),
  Exercise('incline_db_fly', 'Incline Dumbbell Fly', _c, _db),
  Exercise('pec_deck', 'Pec Deck / Butterfly', _c, _m),
  Exercise('cable_crossover', 'Cable Crossover', _c, _cb),
  Exercise('low_high_fly', 'Low-to-High Cable Fly', _c, _cb),
  Exercise('high_low_fly', 'High-to-Low Cable Fly', _c, _cb),
  Exercise('push_up', 'Push-up (Şınav)', _c, _bw),
  Exercise('chest_dip', 'Dips (Göğüs)', _c, _bw),
  Exercise('db_pullover', 'Dumbbell Pullover', _c, _db),
  Exercise('landmine_press', 'Landmine Press', _c, _bb),
  // ---- Sırt ----
  Exercise('lat_pulldown', 'Lat Pulldown', _b, _cb),
  Exercise('close_lat_pulldown', 'Close-Grip Lat Pulldown', _b, _cb),
  Exercise('reverse_lat_pulldown', 'Reverse-Grip Lat Pulldown', _b, _cb),
  Exercise('machine_pulldown', 'Machine Pulldown', _b, _m),
  Exercise('straight_arm_pulldown', 'Straight-Arm Pulldown', _b, _cb),
  Exercise('pull_up', 'Pull-up (Barfiks)', _b, _bw),
  Exercise('chin_up', 'Chin-up', _b, _bw),
  Exercise('assisted_pull_up', 'Assisted Pull-up', _b, _m),
  Exercise('seated_cable_row', 'Seated Cable Row', _b, _cb),
  Exercise('barbell_row', 'Barbell Row', _b, _bb),
  Exercise('pendlay_row', 'Pendlay Row', _b, _bb),
  Exercise('db_row', 'Dumbbell Row (Tek kol)', _b, _db),
  Exercise('chest_supported_row', 'Chest-Supported Row', _b, _db),
  Exercise('t_bar_row', 'T-Bar Row', _b, _bb),
  Exercise('machine_row', 'Machine Row', _b, _m),
  Exercise('hammer_row', 'Hammer Strength Row', _b, _m),
  Exercise('meadows_row', 'Meadows Row', _b, _bb),
  Exercise('inverted_row', 'Inverted Row', _b, _bw),
  Exercise('deadlift', 'Deadlift', _b, _bb),
  Exercise('rack_pull', 'Rack Pull', _b, _bb),
  Exercise('back_extension', 'Back Extension / Hyperextension', _b, _bw),
  Exercise('good_morning', 'Good Morning', _b, _bb),
  // ---- Omuz ----
  Exercise('shoulder_press', 'Shoulder Press', _s, _m),
  Exercise('ohp', 'Overhead Press', _s, _bb),
  Exercise('db_shoulder_press', 'Dumbbell Shoulder Press', _s, _db),
  Exercise('arnold_press', 'Arnold Press', _s, _db),
  Exercise('smith_shoulder_press', 'Smith Shoulder Press', _s, _sm),
  Exercise('lateral_raise', 'Lateral Raise', _s, _db),
  Exercise('cable_lateral_raise', 'Cable Lateral Raise', _s, _cb),
  Exercise('machine_lateral_raise', 'Machine Lateral Raise', _s, _m),
  Exercise('front_raise', 'Front Raise', _s, _db),
  Exercise('rear_delt_fly', 'Rear Delt Fly', _s, _db),
  Exercise('reverse_pec_deck', 'Reverse Pec Deck', _s, _m),
  Exercise('face_pull', 'Face Pull', _s, _cb),
  Exercise('upright_row', 'Upright Row', _s, _bb),
  Exercise('cable_y_raise', 'Cable Y-Raise', _s, _cb),
  Exercise('barbell_shrug', 'Barbell Shrug', _s, _bb),
  Exercise('db_shrug', 'Dumbbell Shrug', _s, _db),
  // ---- Biceps ----
  Exercise('barbell_curl', 'Barbell Curl', _bi, _bb),
  Exercise('ez_curl', 'EZ Bar Curl', _bi, _ez),
  Exercise('db_curl', 'Dumbbell Curl', _bi, _db),
  Exercise('hammer_curl', 'Hammer Curl', _bi, _db),
  Exercise('incline_db_curl', 'Incline Dumbbell Curl', _bi, _db),
  Exercise('preacher_curl', 'Preacher Curl', _bi, _ez),
  Exercise('machine_curl', 'Machine Biceps Curl', _bi, _m),
  Exercise('cable_curl', 'Cable Curl', _bi, _cb),
  Exercise('bayesian_curl', 'Bayesian Cable Curl', _bi, _cb),
  Exercise('concentration_curl', 'Concentration Curl', _bi, _db),
  Exercise('spider_curl', 'Spider Curl', _bi, _db),
  // ---- Triceps ----
  Exercise('rope_pushdown', 'Triceps Pushdown (Halat)', _t, _cb),
  Exercise('bar_pushdown', 'Triceps Pushdown (Bar)', _t, _cb),
  Exercise('overhead_cable_ext', 'Overhead Cable Extension', _t, _cb),
  Exercise('skull_crusher', 'Skull Crusher', _t, _ez),
  Exercise('close_grip_bench', 'Close-Grip Bench Press', _t, _bb),
  Exercise('triceps_dip', 'Dips (Triceps)', _t, _bw),
  Exercise('bench_dip', 'Bench Dips', _t, _bw),
  Exercise('overhead_db_ext', 'Overhead Dumbbell Extension', _t, _db),
  Exercise('db_kickback', 'Dumbbell Kickback', _t, _db),
  Exercise('machine_triceps', 'Machine Triceps Extension', _t, _m),
  // ---- Bacak (ön) ----
  Exercise('squat', 'Back Squat', _q, _bb),
  Exercise('front_squat', 'Front Squat', _q, _bb),
  Exercise('smith_squat', 'Smith Squat', _q, _sm),
  Exercise('hack_squat', 'Hack Squat', _q, _m),
  Exercise('pendulum_squat', 'Pendulum Squat', _q, _m),
  Exercise('belt_squat', 'Belt Squat', _q, _m),
  Exercise('leg_press', 'Leg Press', _q, _m),
  Exercise('leg_extension', 'Leg Extension', _q, _m),
  Exercise('goblet_squat', 'Goblet Squat', _q, _db),
  Exercise('bulgarian_split', 'Bulgarian Split Squat', _q, _db),
  Exercise('walking_lunge', 'Walking Lunge', _q, _db),
  Exercise('reverse_lunge', 'Reverse Lunge', _q, _db),
  Exercise('step_up', 'Step-up', _q, _db),
  Exercise('sissy_squat', 'Sissy Squat', _q, _bw),
  // ---- Arka bacak & kalça ----
  Exercise('rdl', 'Romanian Deadlift', _h, _bb),
  Exercise('db_rdl', 'Dumbbell Romanian Deadlift', _h, _db),
  Exercise('stiff_leg_dl', 'Stiff-Leg Deadlift', _h, _bb),
  Exercise('sumo_deadlift', 'Sumo Deadlift', _h, _bb),
  Exercise('lying_leg_curl', 'Lying Leg Curl', _h, _m),
  Exercise('seated_leg_curl', 'Seated Leg Curl', _h, _m),
  Exercise('standing_leg_curl', 'Standing Leg Curl', _h, _m),
  Exercise('nordic_curl', 'Nordic Curl', _h, _bw),
  Exercise('hip_thrust', 'Hip Thrust', _h, _bb),
  Exercise('machine_hip_thrust', 'Machine Hip Thrust', _h, _m),
  Exercise('glute_bridge', 'Glute Bridge', _h, _bw),
  Exercise('cable_kickback', 'Cable Glute Kickback', _h, _cb),
  Exercise('hip_abduction', 'Hip Abduction (Dış bacak)', _h, _m),
  Exercise('hip_adduction', 'Hip Adduction (İç bacak)', _h, _m),
  Exercise('kb_swing', 'Kettlebell Swing', _h, _kb),
  // ---- Baldır ----
  Exercise('standing_calf', 'Standing Calf Raise', _ca, _m),
  Exercise('seated_calf', 'Seated Calf Raise', _ca, _m),
  Exercise('leg_press_calf', 'Leg Press Calf Raise', _ca, _m),
  Exercise('smith_calf', 'Smith Calf Raise', _ca, _sm),
  Exercise('donkey_calf', 'Donkey Calf Raise', _ca, _m),
  // ---- Karın & core ----
  Exercise('crunch', 'Crunch', _co, _bw),
  Exercise('cable_crunch', 'Cable Crunch', _co, _cb),
  Exercise('machine_crunch', 'Machine Crunch', _co, _m),
  Exercise('decline_situp', 'Decline Sit-up', _co, _bw),
  Exercise('hanging_leg_raise', 'Hanging Leg Raise', _co, _bw),
  Exercise('captains_chair', 'Captain\'s Chair Knee Raise', _co, _bw),
  Exercise('plank', 'Plank', _co, _bw, timed: true),
  Exercise('side_plank', 'Side Plank', _co, _bw, timed: true),
  Exercise('russian_twist', 'Russian Twist', _co, _bw),
  Exercise('ab_wheel', 'Ab Wheel Rollout', _co, _o),
  Exercise('woodchopper', 'Cable Woodchopper', _co, _cb),
  Exercise('pallof_press', 'Pallof Press', _co, _cb),
  Exercise('dead_bug', 'Dead Bug', _co, _bw),
  Exercise('mountain_climber', 'Mountain Climber', _co, _bw, timed: true),
  // ---- Ön kol ----
  Exercise('wrist_curl', 'Wrist Curl', _f, _db),
  Exercise('reverse_wrist_curl', 'Reverse Wrist Curl', _f, _db),
  Exercise('reverse_curl', 'Reverse Curl', _f, _ez),
  Exercise('farmers_walk', 'Farmer\'s Walk', _f, _db, timed: true),
  Exercise('dead_hang', 'Dead Hang', _f, _bw, timed: true),
  // ---- Tüm vücut ----
  Exercise('power_clean', 'Power Clean', _fb, _bb),
  Exercise('clean_jerk', 'Clean and Jerk', _fb, _bb),
  Exercise('snatch', 'Snatch', _fb, _bb),
  Exercise('thruster', 'Thruster', _fb, _bb),
  Exercise('burpee', 'Burpee', _fb, _bw),
  Exercise('sled_push', 'Sled Push', _fb, _o),
  Exercise('battle_rope', 'Battle Rope', _fb, _o, timed: true),
  Exercise('turkish_getup', 'Turkish Get-up', _fb, _kb),
];

/// Case- and Turkish-letter-insensitive search key.
String searchKey(String s) => s
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('İ', 'i')
    .replaceAll('i̇', 'i')
    .replaceAll('ş', 's')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c')
    .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
