/// Which way the body faces in a progress photo.
enum PhotoPose {
  front('Ön'),
  side('Yan'),
  back('Arka'),
  other('Diğer');

  final String label;
  const PhotoPose(this.label);
}

/// A progress photo. The image itself lives in [PhotoFiles] under [file].
class ProgressPhoto {
  final String id;
  final DateTime date;
  final PhotoPose pose;
  final String file;

  const ProgressPhoto({
    required this.id,
    required this.date,
    required this.pose,
    required this.file,
  });

  ProgressPhoto copyWith({DateTime? date, PhotoPose? pose}) => ProgressPhoto(
    id: id,
    date: date ?? this.date,
    pose: pose ?? this.pose,
    file: file,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'pose': pose.name,
    'file': file,
  };

  factory ProgressPhoto.fromJson(Map<String, dynamic> j) => ProgressPhoto(
    id: j['id'] as String,
    date: DateTime.parse(j['date'] as String),
    pose: PhotoPose.values.firstWhere(
      (p) => p.name == j['pose'],
      orElse: () => PhotoPose.other,
    ),
    file: j['file'] as String,
  );
}
