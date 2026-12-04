// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $ProfilesTable extends Profiles
    with TableInfo<$ProfilesTable, ProfileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
    'synced_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('me'),
  );
  static const VerificationMeta _weightKgMeta = const VerificationMeta(
    'weightKg',
  );
  @override
  late final GeneratedColumn<double> weightKg = GeneratedColumn<double>(
    'weight_kg',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _birthYearMeta = const VerificationMeta(
    'birthYear',
  );
  @override
  late final GeneratedColumn<int> birthYear = GeneratedColumn<int>(
    'birth_year',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _experienceLevelMeta = const VerificationMeta(
    'experienceLevel',
  );
  @override
  late final GeneratedColumn<String> experienceLevel = GeneratedColumn<String>(
    'experience_level',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('beginner'),
  );
  static const VerificationMeta _maxHeartRateMeta = const VerificationMeta(
    'maxHeartRate',
  );
  @override
  late final GeneratedColumn<int> maxHeartRate = GeneratedColumn<int>(
    'max_heart_rate',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _unitsMeta = const VerificationMeta('units');
  @override
  late final GeneratedColumn<String> units = GeneratedColumn<String>(
    'units',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('metric'),
  );
  static const VerificationMeta _languageMeta = const VerificationMeta(
    'language',
  );
  @override
  late final GeneratedColumn<String> language = GeneratedColumn<String>(
    'language',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('en'),
  );
  static const VerificationMeta _highCarbEnabledMeta = const VerificationMeta(
    'highCarbEnabled',
  );
  @override
  late final GeneratedColumn<bool> highCarbEnabled = GeneratedColumn<bool>(
    'high_carb_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("high_carb_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _cueConfirmationMeta = const VerificationMeta(
    'cueConfirmation',
  );
  @override
  late final GeneratedColumn<String> cueConfirmation = GeneratedColumn<String>(
    'cue_confirmation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('assume_done'),
  );
  static const VerificationMeta _routeBackupMeta = const VerificationMeta(
    'routeBackup',
  );
  @override
  late final GeneratedColumn<bool> routeBackup = GeneratedColumn<bool>(
    'route_backup',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("route_backup" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _consentVersionMeta = const VerificationMeta(
    'consentVersion',
  );
  @override
  late final GeneratedColumn<int> consentVersion = GeneratedColumn<int>(
    'consent_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _consentedAtMeta = const VerificationMeta(
    'consentedAt',
  );
  @override
  late final GeneratedColumn<DateTime> consentedAt = GeneratedColumn<DateTime>(
    'consented_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    weightKg,
    birthYear,
    experienceLevel,
    maxHeartRate,
    units,
    language,
    highCarbEnabled,
    cueConfirmation,
    routeBackup,
    consentVersion,
    consentedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProfileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('weight_kg')) {
      context.handle(
        _weightKgMeta,
        weightKg.isAcceptableOrUnknown(data['weight_kg']!, _weightKgMeta),
      );
    } else if (isInserting) {
      context.missing(_weightKgMeta);
    }
    if (data.containsKey('birth_year')) {
      context.handle(
        _birthYearMeta,
        birthYear.isAcceptableOrUnknown(data['birth_year']!, _birthYearMeta),
      );
    } else if (isInserting) {
      context.missing(_birthYearMeta);
    }
    if (data.containsKey('experience_level')) {
      context.handle(
        _experienceLevelMeta,
        experienceLevel.isAcceptableOrUnknown(
          data['experience_level']!,
          _experienceLevelMeta,
        ),
      );
    }
    if (data.containsKey('max_heart_rate')) {
      context.handle(
        _maxHeartRateMeta,
        maxHeartRate.isAcceptableOrUnknown(
          data['max_heart_rate']!,
          _maxHeartRateMeta,
        ),
      );
    }
    if (data.containsKey('units')) {
      context.handle(
        _unitsMeta,
        units.isAcceptableOrUnknown(data['units']!, _unitsMeta),
      );
    }
    if (data.containsKey('language')) {
      context.handle(
        _languageMeta,
        language.isAcceptableOrUnknown(data['language']!, _languageMeta),
      );
    }
    if (data.containsKey('high_carb_enabled')) {
      context.handle(
        _highCarbEnabledMeta,
        highCarbEnabled.isAcceptableOrUnknown(
          data['high_carb_enabled']!,
          _highCarbEnabledMeta,
        ),
      );
    }
    if (data.containsKey('cue_confirmation')) {
      context.handle(
        _cueConfirmationMeta,
        cueConfirmation.isAcceptableOrUnknown(
          data['cue_confirmation']!,
          _cueConfirmationMeta,
        ),
      );
    }
    if (data.containsKey('route_backup')) {
      context.handle(
        _routeBackupMeta,
        routeBackup.isAcceptableOrUnknown(
          data['route_backup']!,
          _routeBackupMeta,
        ),
      );
    }
    if (data.containsKey('consent_version')) {
      context.handle(
        _consentVersionMeta,
        consentVersion.isAcceptableOrUnknown(
          data['consent_version']!,
          _consentVersionMeta,
        ),
      );
    }
    if (data.containsKey('consented_at')) {
      context.handle(
        _consentedAtMeta,
        consentedAt.isAcceptableOrUnknown(
          data['consented_at']!,
          _consentedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ProfileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProfileRow(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}synced_at'],
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      weightKg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}weight_kg'],
      )!,
      birthYear: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}birth_year'],
      )!,
      experienceLevel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}experience_level'],
      )!,
      maxHeartRate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_heart_rate'],
      ),
      units: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}units'],
      )!,
      language: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}language'],
      )!,
      highCarbEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}high_carb_enabled'],
      )!,
      cueConfirmation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cue_confirmation'],
      )!,
      routeBackup: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}route_backup'],
      )!,
      consentVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}consent_version'],
      ),
      consentedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}consented_at'],
      ),
    );
  }

  @override
  $ProfilesTable createAlias(String alias) {
    return $ProfilesTable(attachedDatabase, alias);
  }
}

class ProfileRow extends DataClass implements Insertable<ProfileRow> {
  /// When the row was last edited on a phone. The newest edit wins.
  final DateTime updatedAt;

  /// Soft delete: the row stays so the deletion itself can sync.
  final DateTime? deletedAt;

  /// The server's stamp from the last time this row was pulled or pushed.
  final DateTime? syncedAt;

  /// Local only: true while the row has an edit the server has not seen.
  final bool dirty;
  final String id;
  final double weightKg;
  final int birthYear;
  final String experienceLevel;
  final int? maxHeartRate;
  final String units;
  final String language;
  final bool highCarbEnabled;
  final String cueConfirmation;

  /// Whether raw GPS tracks may leave the phone. Off unless the rider
  /// turns it on.
  final bool routeBackup;
  final int? consentVersion;
  final DateTime? consentedAt;
  const ProfileRow({
    required this.updatedAt,
    this.deletedAt,
    this.syncedAt,
    required this.dirty,
    required this.id,
    required this.weightKg,
    required this.birthYear,
    required this.experienceLevel,
    this.maxHeartRate,
    required this.units,
    required this.language,
    required this.highCarbEnabled,
    required this.cueConfirmation,
    required this.routeBackup,
    this.consentVersion,
    this.consentedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<DateTime>(syncedAt);
    }
    map['dirty'] = Variable<bool>(dirty);
    map['id'] = Variable<String>(id);
    map['weight_kg'] = Variable<double>(weightKg);
    map['birth_year'] = Variable<int>(birthYear);
    map['experience_level'] = Variable<String>(experienceLevel);
    if (!nullToAbsent || maxHeartRate != null) {
      map['max_heart_rate'] = Variable<int>(maxHeartRate);
    }
    map['units'] = Variable<String>(units);
    map['language'] = Variable<String>(language);
    map['high_carb_enabled'] = Variable<bool>(highCarbEnabled);
    map['cue_confirmation'] = Variable<String>(cueConfirmation);
    map['route_backup'] = Variable<bool>(routeBackup);
    if (!nullToAbsent || consentVersion != null) {
      map['consent_version'] = Variable<int>(consentVersion);
    }
    if (!nullToAbsent || consentedAt != null) {
      map['consented_at'] = Variable<DateTime>(consentedAt);
    }
    return map;
  }

  ProfilesCompanion toCompanion(bool nullToAbsent) {
    return ProfilesCompanion(
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
      dirty: Value(dirty),
      id: Value(id),
      weightKg: Value(weightKg),
      birthYear: Value(birthYear),
      experienceLevel: Value(experienceLevel),
      maxHeartRate: maxHeartRate == null && nullToAbsent
          ? const Value.absent()
          : Value(maxHeartRate),
      units: Value(units),
      language: Value(language),
      highCarbEnabled: Value(highCarbEnabled),
      cueConfirmation: Value(cueConfirmation),
      routeBackup: Value(routeBackup),
      consentVersion: consentVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(consentVersion),
      consentedAt: consentedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(consentedAt),
    );
  }

  factory ProfileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProfileRow(
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      syncedAt: serializer.fromJson<DateTime?>(json['syncedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
      id: serializer.fromJson<String>(json['id']),
      weightKg: serializer.fromJson<double>(json['weightKg']),
      birthYear: serializer.fromJson<int>(json['birthYear']),
      experienceLevel: serializer.fromJson<String>(json['experienceLevel']),
      maxHeartRate: serializer.fromJson<int?>(json['maxHeartRate']),
      units: serializer.fromJson<String>(json['units']),
      language: serializer.fromJson<String>(json['language']),
      highCarbEnabled: serializer.fromJson<bool>(json['highCarbEnabled']),
      cueConfirmation: serializer.fromJson<String>(json['cueConfirmation']),
      routeBackup: serializer.fromJson<bool>(json['routeBackup']),
      consentVersion: serializer.fromJson<int?>(json['consentVersion']),
      consentedAt: serializer.fromJson<DateTime?>(json['consentedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'syncedAt': serializer.toJson<DateTime?>(syncedAt),
      'dirty': serializer.toJson<bool>(dirty),
      'id': serializer.toJson<String>(id),
      'weightKg': serializer.toJson<double>(weightKg),
      'birthYear': serializer.toJson<int>(birthYear),
      'experienceLevel': serializer.toJson<String>(experienceLevel),
      'maxHeartRate': serializer.toJson<int?>(maxHeartRate),
      'units': serializer.toJson<String>(units),
      'language': serializer.toJson<String>(language),
      'highCarbEnabled': serializer.toJson<bool>(highCarbEnabled),
      'cueConfirmation': serializer.toJson<String>(cueConfirmation),
      'routeBackup': serializer.toJson<bool>(routeBackup),
      'consentVersion': serializer.toJson<int?>(consentVersion),
      'consentedAt': serializer.toJson<DateTime?>(consentedAt),
    };
  }

  ProfileRow copyWith({
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<DateTime?> syncedAt = const Value.absent(),
    bool? dirty,
    String? id,
    double? weightKg,
    int? birthYear,
    String? experienceLevel,
    Value<int?> maxHeartRate = const Value.absent(),
    String? units,
    String? language,
    bool? highCarbEnabled,
    String? cueConfirmation,
    bool? routeBackup,
    Value<int?> consentVersion = const Value.absent(),
    Value<DateTime?> consentedAt = const Value.absent(),
  }) => ProfileRow(
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
    dirty: dirty ?? this.dirty,
    id: id ?? this.id,
    weightKg: weightKg ?? this.weightKg,
    birthYear: birthYear ?? this.birthYear,
    experienceLevel: experienceLevel ?? this.experienceLevel,
    maxHeartRate: maxHeartRate.present ? maxHeartRate.value : this.maxHeartRate,
    units: units ?? this.units,
    language: language ?? this.language,
    highCarbEnabled: highCarbEnabled ?? this.highCarbEnabled,
    cueConfirmation: cueConfirmation ?? this.cueConfirmation,
    routeBackup: routeBackup ?? this.routeBackup,
    consentVersion: consentVersion.present
        ? consentVersion.value
        : this.consentVersion,
    consentedAt: consentedAt.present ? consentedAt.value : this.consentedAt,
  );
  ProfileRow copyWithCompanion(ProfilesCompanion data) {
    return ProfileRow(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
      id: data.id.present ? data.id.value : this.id,
      weightKg: data.weightKg.present ? data.weightKg.value : this.weightKg,
      birthYear: data.birthYear.present ? data.birthYear.value : this.birthYear,
      experienceLevel: data.experienceLevel.present
          ? data.experienceLevel.value
          : this.experienceLevel,
      maxHeartRate: data.maxHeartRate.present
          ? data.maxHeartRate.value
          : this.maxHeartRate,
      units: data.units.present ? data.units.value : this.units,
      language: data.language.present ? data.language.value : this.language,
      highCarbEnabled: data.highCarbEnabled.present
          ? data.highCarbEnabled.value
          : this.highCarbEnabled,
      cueConfirmation: data.cueConfirmation.present
          ? data.cueConfirmation.value
          : this.cueConfirmation,
      routeBackup: data.routeBackup.present
          ? data.routeBackup.value
          : this.routeBackup,
      consentVersion: data.consentVersion.present
          ? data.consentVersion.value
          : this.consentVersion,
      consentedAt: data.consentedAt.present
          ? data.consentedAt.value
          : this.consentedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProfileRow(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('weightKg: $weightKg, ')
          ..write('birthYear: $birthYear, ')
          ..write('experienceLevel: $experienceLevel, ')
          ..write('maxHeartRate: $maxHeartRate, ')
          ..write('units: $units, ')
          ..write('language: $language, ')
          ..write('highCarbEnabled: $highCarbEnabled, ')
          ..write('cueConfirmation: $cueConfirmation, ')
          ..write('routeBackup: $routeBackup, ')
          ..write('consentVersion: $consentVersion, ')
          ..write('consentedAt: $consentedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    weightKg,
    birthYear,
    experienceLevel,
    maxHeartRate,
    units,
    language,
    highCarbEnabled,
    cueConfirmation,
    routeBackup,
    consentVersion,
    consentedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProfileRow &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.syncedAt == this.syncedAt &&
          other.dirty == this.dirty &&
          other.id == this.id &&
          other.weightKg == this.weightKg &&
          other.birthYear == this.birthYear &&
          other.experienceLevel == this.experienceLevel &&
          other.maxHeartRate == this.maxHeartRate &&
          other.units == this.units &&
          other.language == this.language &&
          other.highCarbEnabled == this.highCarbEnabled &&
          other.cueConfirmation == this.cueConfirmation &&
          other.routeBackup == this.routeBackup &&
          other.consentVersion == this.consentVersion &&
          other.consentedAt == this.consentedAt);
}

class ProfilesCompanion extends UpdateCompanion<ProfileRow> {
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<DateTime?> syncedAt;
  final Value<bool> dirty;
  final Value<String> id;
  final Value<double> weightKg;
  final Value<int> birthYear;
  final Value<String> experienceLevel;
  final Value<int?> maxHeartRate;
  final Value<String> units;
  final Value<String> language;
  final Value<bool> highCarbEnabled;
  final Value<String> cueConfirmation;
  final Value<bool> routeBackup;
  final Value<int?> consentVersion;
  final Value<DateTime?> consentedAt;
  final Value<int> rowid;
  const ProfilesCompanion({
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.id = const Value.absent(),
    this.weightKg = const Value.absent(),
    this.birthYear = const Value.absent(),
    this.experienceLevel = const Value.absent(),
    this.maxHeartRate = const Value.absent(),
    this.units = const Value.absent(),
    this.language = const Value.absent(),
    this.highCarbEnabled = const Value.absent(),
    this.cueConfirmation = const Value.absent(),
    this.routeBackup = const Value.absent(),
    this.consentVersion = const Value.absent(),
    this.consentedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProfilesCompanion.insert({
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.id = const Value.absent(),
    required double weightKg,
    required int birthYear,
    this.experienceLevel = const Value.absent(),
    this.maxHeartRate = const Value.absent(),
    this.units = const Value.absent(),
    this.language = const Value.absent(),
    this.highCarbEnabled = const Value.absent(),
    this.cueConfirmation = const Value.absent(),
    this.routeBackup = const Value.absent(),
    this.consentVersion = const Value.absent(),
    this.consentedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : updatedAt = Value(updatedAt),
       weightKg = Value(weightKg),
       birthYear = Value(birthYear);
  static Insertable<ProfileRow> custom({
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<DateTime>? syncedAt,
    Expression<bool>? dirty,
    Expression<String>? id,
    Expression<double>? weightKg,
    Expression<int>? birthYear,
    Expression<String>? experienceLevel,
    Expression<int>? maxHeartRate,
    Expression<String>? units,
    Expression<String>? language,
    Expression<bool>? highCarbEnabled,
    Expression<String>? cueConfirmation,
    Expression<bool>? routeBackup,
    Expression<int>? consentVersion,
    Expression<DateTime>? consentedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (dirty != null) 'dirty': dirty,
      if (id != null) 'id': id,
      if (weightKg != null) 'weight_kg': weightKg,
      if (birthYear != null) 'birth_year': birthYear,
      if (experienceLevel != null) 'experience_level': experienceLevel,
      if (maxHeartRate != null) 'max_heart_rate': maxHeartRate,
      if (units != null) 'units': units,
      if (language != null) 'language': language,
      if (highCarbEnabled != null) 'high_carb_enabled': highCarbEnabled,
      if (cueConfirmation != null) 'cue_confirmation': cueConfirmation,
      if (routeBackup != null) 'route_backup': routeBackup,
      if (consentVersion != null) 'consent_version': consentVersion,
      if (consentedAt != null) 'consented_at': consentedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProfilesCompanion copyWith({
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<DateTime?>? syncedAt,
    Value<bool>? dirty,
    Value<String>? id,
    Value<double>? weightKg,
    Value<int>? birthYear,
    Value<String>? experienceLevel,
    Value<int?>? maxHeartRate,
    Value<String>? units,
    Value<String>? language,
    Value<bool>? highCarbEnabled,
    Value<String>? cueConfirmation,
    Value<bool>? routeBackup,
    Value<int?>? consentVersion,
    Value<DateTime?>? consentedAt,
    Value<int>? rowid,
  }) {
    return ProfilesCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncedAt: syncedAt ?? this.syncedAt,
      dirty: dirty ?? this.dirty,
      id: id ?? this.id,
      weightKg: weightKg ?? this.weightKg,
      birthYear: birthYear ?? this.birthYear,
      experienceLevel: experienceLevel ?? this.experienceLevel,
      maxHeartRate: maxHeartRate ?? this.maxHeartRate,
      units: units ?? this.units,
      language: language ?? this.language,
      highCarbEnabled: highCarbEnabled ?? this.highCarbEnabled,
      cueConfirmation: cueConfirmation ?? this.cueConfirmation,
      routeBackup: routeBackup ?? this.routeBackup,
      consentVersion: consentVersion ?? this.consentVersion,
      consentedAt: consentedAt ?? this.consentedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (weightKg.present) {
      map['weight_kg'] = Variable<double>(weightKg.value);
    }
    if (birthYear.present) {
      map['birth_year'] = Variable<int>(birthYear.value);
    }
    if (experienceLevel.present) {
      map['experience_level'] = Variable<String>(experienceLevel.value);
    }
    if (maxHeartRate.present) {
      map['max_heart_rate'] = Variable<int>(maxHeartRate.value);
    }
    if (units.present) {
      map['units'] = Variable<String>(units.value);
    }
    if (language.present) {
      map['language'] = Variable<String>(language.value);
    }
    if (highCarbEnabled.present) {
      map['high_carb_enabled'] = Variable<bool>(highCarbEnabled.value);
    }
    if (cueConfirmation.present) {
      map['cue_confirmation'] = Variable<String>(cueConfirmation.value);
    }
    if (routeBackup.present) {
      map['route_backup'] = Variable<bool>(routeBackup.value);
    }
    if (consentVersion.present) {
      map['consent_version'] = Variable<int>(consentVersion.value);
    }
    if (consentedAt.present) {
      map['consented_at'] = Variable<DateTime>(consentedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProfilesCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('weightKg: $weightKg, ')
          ..write('birthYear: $birthYear, ')
          ..write('experienceLevel: $experienceLevel, ')
          ..write('maxHeartRate: $maxHeartRate, ')
          ..write('units: $units, ')
          ..write('language: $language, ')
          ..write('highCarbEnabled: $highCarbEnabled, ')
          ..write('cueConfirmation: $cueConfirmation, ')
          ..write('routeBackup: $routeBackup, ')
          ..write('consentVersion: $consentVersion, ')
          ..write('consentedAt: $consentedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SweatTestsTable extends SweatTests
    with TableInfo<$SweatTestsTable, SweatTestRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SweatTestsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
    'synced_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _testedAtMeta = const VerificationMeta(
    'testedAt',
  );
  @override
  late final GeneratedColumn<DateTime> testedAt = GeneratedColumn<DateTime>(
    'tested_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weightBeforeKgMeta = const VerificationMeta(
    'weightBeforeKg',
  );
  @override
  late final GeneratedColumn<double> weightBeforeKg = GeneratedColumn<double>(
    'weight_before_kg',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weightAfterKgMeta = const VerificationMeta(
    'weightAfterKg',
  );
  @override
  late final GeneratedColumn<double> weightAfterKg = GeneratedColumn<double>(
    'weight_after_kg',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fluidDrunkMlMeta = const VerificationMeta(
    'fluidDrunkMl',
  );
  @override
  late final GeneratedColumn<int> fluidDrunkMl = GeneratedColumn<int>(
    'fluid_drunk_ml',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _urineMlMeta = const VerificationMeta(
    'urineMl',
  );
  @override
  late final GeneratedColumn<int> urineMl = GeneratedColumn<int>(
    'urine_ml',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durationMinMeta = const VerificationMeta(
    'durationMin',
  );
  @override
  late final GeneratedColumn<int> durationMin = GeneratedColumn<int>(
    'duration_min',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _heatIndexCMeta = const VerificationMeta(
    'heatIndexC',
  );
  @override
  late final GeneratedColumn<double> heatIndexC = GeneratedColumn<double>(
    'heat_index_c',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sweatRateLPerHMeta = const VerificationMeta(
    'sweatRateLPerH',
  );
  @override
  late final GeneratedColumn<double> sweatRateLPerH = GeneratedColumn<double>(
    'sweat_rate_l_per_h',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    testedAt,
    weightBeforeKg,
    weightAfterKg,
    fluidDrunkMl,
    urineMl,
    durationMin,
    heatIndexC,
    sweatRateLPerH,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sweat_tests';
  @override
  VerificationContext validateIntegrity(
    Insertable<SweatTestRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('tested_at')) {
      context.handle(
        _testedAtMeta,
        testedAt.isAcceptableOrUnknown(data['tested_at']!, _testedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_testedAtMeta);
    }
    if (data.containsKey('weight_before_kg')) {
      context.handle(
        _weightBeforeKgMeta,
        weightBeforeKg.isAcceptableOrUnknown(
          data['weight_before_kg']!,
          _weightBeforeKgMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_weightBeforeKgMeta);
    }
    if (data.containsKey('weight_after_kg')) {
      context.handle(
        _weightAfterKgMeta,
        weightAfterKg.isAcceptableOrUnknown(
          data['weight_after_kg']!,
          _weightAfterKgMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_weightAfterKgMeta);
    }
    if (data.containsKey('fluid_drunk_ml')) {
      context.handle(
        _fluidDrunkMlMeta,
        fluidDrunkMl.isAcceptableOrUnknown(
          data['fluid_drunk_ml']!,
          _fluidDrunkMlMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fluidDrunkMlMeta);
    }
    if (data.containsKey('urine_ml')) {
      context.handle(
        _urineMlMeta,
        urineMl.isAcceptableOrUnknown(data['urine_ml']!, _urineMlMeta),
      );
    }
    if (data.containsKey('duration_min')) {
      context.handle(
        _durationMinMeta,
        durationMin.isAcceptableOrUnknown(
          data['duration_min']!,
          _durationMinMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_durationMinMeta);
    }
    if (data.containsKey('heat_index_c')) {
      context.handle(
        _heatIndexCMeta,
        heatIndexC.isAcceptableOrUnknown(
          data['heat_index_c']!,
          _heatIndexCMeta,
        ),
      );
    }
    if (data.containsKey('sweat_rate_l_per_h')) {
      context.handle(
        _sweatRateLPerHMeta,
        sweatRateLPerH.isAcceptableOrUnknown(
          data['sweat_rate_l_per_h']!,
          _sweatRateLPerHMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sweatRateLPerHMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SweatTestRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SweatTestRow(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}synced_at'],
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      testedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}tested_at'],
      )!,
      weightBeforeKg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}weight_before_kg'],
      )!,
      weightAfterKg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}weight_after_kg'],
      )!,
      fluidDrunkMl: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fluid_drunk_ml'],
      )!,
      urineMl: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}urine_ml'],
      )!,
      durationMin: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_min'],
      )!,
      heatIndexC: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}heat_index_c'],
      ),
      sweatRateLPerH: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sweat_rate_l_per_h'],
      )!,
    );
  }

  @override
  $SweatTestsTable createAlias(String alias) {
    return $SweatTestsTable(attachedDatabase, alias);
  }
}

class SweatTestRow extends DataClass implements Insertable<SweatTestRow> {
  /// When the row was last edited on a phone. The newest edit wins.
  final DateTime updatedAt;

  /// Soft delete: the row stays so the deletion itself can sync.
  final DateTime? deletedAt;

  /// The server's stamp from the last time this row was pulled or pushed.
  final DateTime? syncedAt;

  /// Local only: true while the row has an edit the server has not seen.
  final bool dirty;
  final String id;
  final DateTime testedAt;
  final double weightBeforeKg;
  final double weightAfterKg;
  final int fluidDrunkMl;
  final int urineMl;
  final int durationMin;
  final double? heatIndexC;
  final double sweatRateLPerH;
  const SweatTestRow({
    required this.updatedAt,
    this.deletedAt,
    this.syncedAt,
    required this.dirty,
    required this.id,
    required this.testedAt,
    required this.weightBeforeKg,
    required this.weightAfterKg,
    required this.fluidDrunkMl,
    required this.urineMl,
    required this.durationMin,
    this.heatIndexC,
    required this.sweatRateLPerH,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<DateTime>(syncedAt);
    }
    map['dirty'] = Variable<bool>(dirty);
    map['id'] = Variable<String>(id);
    map['tested_at'] = Variable<DateTime>(testedAt);
    map['weight_before_kg'] = Variable<double>(weightBeforeKg);
    map['weight_after_kg'] = Variable<double>(weightAfterKg);
    map['fluid_drunk_ml'] = Variable<int>(fluidDrunkMl);
    map['urine_ml'] = Variable<int>(urineMl);
    map['duration_min'] = Variable<int>(durationMin);
    if (!nullToAbsent || heatIndexC != null) {
      map['heat_index_c'] = Variable<double>(heatIndexC);
    }
    map['sweat_rate_l_per_h'] = Variable<double>(sweatRateLPerH);
    return map;
  }

  SweatTestsCompanion toCompanion(bool nullToAbsent) {
    return SweatTestsCompanion(
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
      dirty: Value(dirty),
      id: Value(id),
      testedAt: Value(testedAt),
      weightBeforeKg: Value(weightBeforeKg),
      weightAfterKg: Value(weightAfterKg),
      fluidDrunkMl: Value(fluidDrunkMl),
      urineMl: Value(urineMl),
      durationMin: Value(durationMin),
      heatIndexC: heatIndexC == null && nullToAbsent
          ? const Value.absent()
          : Value(heatIndexC),
      sweatRateLPerH: Value(sweatRateLPerH),
    );
  }

  factory SweatTestRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SweatTestRow(
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      syncedAt: serializer.fromJson<DateTime?>(json['syncedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
      id: serializer.fromJson<String>(json['id']),
      testedAt: serializer.fromJson<DateTime>(json['testedAt']),
      weightBeforeKg: serializer.fromJson<double>(json['weightBeforeKg']),
      weightAfterKg: serializer.fromJson<double>(json['weightAfterKg']),
      fluidDrunkMl: serializer.fromJson<int>(json['fluidDrunkMl']),
      urineMl: serializer.fromJson<int>(json['urineMl']),
      durationMin: serializer.fromJson<int>(json['durationMin']),
      heatIndexC: serializer.fromJson<double?>(json['heatIndexC']),
      sweatRateLPerH: serializer.fromJson<double>(json['sweatRateLPerH']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'syncedAt': serializer.toJson<DateTime?>(syncedAt),
      'dirty': serializer.toJson<bool>(dirty),
      'id': serializer.toJson<String>(id),
      'testedAt': serializer.toJson<DateTime>(testedAt),
      'weightBeforeKg': serializer.toJson<double>(weightBeforeKg),
      'weightAfterKg': serializer.toJson<double>(weightAfterKg),
      'fluidDrunkMl': serializer.toJson<int>(fluidDrunkMl),
      'urineMl': serializer.toJson<int>(urineMl),
      'durationMin': serializer.toJson<int>(durationMin),
      'heatIndexC': serializer.toJson<double?>(heatIndexC),
      'sweatRateLPerH': serializer.toJson<double>(sweatRateLPerH),
    };
  }

  SweatTestRow copyWith({
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<DateTime?> syncedAt = const Value.absent(),
    bool? dirty,
    String? id,
    DateTime? testedAt,
    double? weightBeforeKg,
    double? weightAfterKg,
    int? fluidDrunkMl,
    int? urineMl,
    int? durationMin,
    Value<double?> heatIndexC = const Value.absent(),
    double? sweatRateLPerH,
  }) => SweatTestRow(
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
    dirty: dirty ?? this.dirty,
    id: id ?? this.id,
    testedAt: testedAt ?? this.testedAt,
    weightBeforeKg: weightBeforeKg ?? this.weightBeforeKg,
    weightAfterKg: weightAfterKg ?? this.weightAfterKg,
    fluidDrunkMl: fluidDrunkMl ?? this.fluidDrunkMl,
    urineMl: urineMl ?? this.urineMl,
    durationMin: durationMin ?? this.durationMin,
    heatIndexC: heatIndexC.present ? heatIndexC.value : this.heatIndexC,
    sweatRateLPerH: sweatRateLPerH ?? this.sweatRateLPerH,
  );
  SweatTestRow copyWithCompanion(SweatTestsCompanion data) {
    return SweatTestRow(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
      id: data.id.present ? data.id.value : this.id,
      testedAt: data.testedAt.present ? data.testedAt.value : this.testedAt,
      weightBeforeKg: data.weightBeforeKg.present
          ? data.weightBeforeKg.value
          : this.weightBeforeKg,
      weightAfterKg: data.weightAfterKg.present
          ? data.weightAfterKg.value
          : this.weightAfterKg,
      fluidDrunkMl: data.fluidDrunkMl.present
          ? data.fluidDrunkMl.value
          : this.fluidDrunkMl,
      urineMl: data.urineMl.present ? data.urineMl.value : this.urineMl,
      durationMin: data.durationMin.present
          ? data.durationMin.value
          : this.durationMin,
      heatIndexC: data.heatIndexC.present
          ? data.heatIndexC.value
          : this.heatIndexC,
      sweatRateLPerH: data.sweatRateLPerH.present
          ? data.sweatRateLPerH.value
          : this.sweatRateLPerH,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SweatTestRow(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('testedAt: $testedAt, ')
          ..write('weightBeforeKg: $weightBeforeKg, ')
          ..write('weightAfterKg: $weightAfterKg, ')
          ..write('fluidDrunkMl: $fluidDrunkMl, ')
          ..write('urineMl: $urineMl, ')
          ..write('durationMin: $durationMin, ')
          ..write('heatIndexC: $heatIndexC, ')
          ..write('sweatRateLPerH: $sweatRateLPerH')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    testedAt,
    weightBeforeKg,
    weightAfterKg,
    fluidDrunkMl,
    urineMl,
    durationMin,
    heatIndexC,
    sweatRateLPerH,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SweatTestRow &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.syncedAt == this.syncedAt &&
          other.dirty == this.dirty &&
          other.id == this.id &&
          other.testedAt == this.testedAt &&
          other.weightBeforeKg == this.weightBeforeKg &&
          other.weightAfterKg == this.weightAfterKg &&
          other.fluidDrunkMl == this.fluidDrunkMl &&
          other.urineMl == this.urineMl &&
          other.durationMin == this.durationMin &&
          other.heatIndexC == this.heatIndexC &&
          other.sweatRateLPerH == this.sweatRateLPerH);
}

class SweatTestsCompanion extends UpdateCompanion<SweatTestRow> {
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<DateTime?> syncedAt;
  final Value<bool> dirty;
  final Value<String> id;
  final Value<DateTime> testedAt;
  final Value<double> weightBeforeKg;
  final Value<double> weightAfterKg;
  final Value<int> fluidDrunkMl;
  final Value<int> urineMl;
  final Value<int> durationMin;
  final Value<double?> heatIndexC;
  final Value<double> sweatRateLPerH;
  final Value<int> rowid;
  const SweatTestsCompanion({
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.id = const Value.absent(),
    this.testedAt = const Value.absent(),
    this.weightBeforeKg = const Value.absent(),
    this.weightAfterKg = const Value.absent(),
    this.fluidDrunkMl = const Value.absent(),
    this.urineMl = const Value.absent(),
    this.durationMin = const Value.absent(),
    this.heatIndexC = const Value.absent(),
    this.sweatRateLPerH = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SweatTestsCompanion.insert({
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    required String id,
    required DateTime testedAt,
    required double weightBeforeKg,
    required double weightAfterKg,
    required int fluidDrunkMl,
    this.urineMl = const Value.absent(),
    required int durationMin,
    this.heatIndexC = const Value.absent(),
    required double sweatRateLPerH,
    this.rowid = const Value.absent(),
  }) : updatedAt = Value(updatedAt),
       id = Value(id),
       testedAt = Value(testedAt),
       weightBeforeKg = Value(weightBeforeKg),
       weightAfterKg = Value(weightAfterKg),
       fluidDrunkMl = Value(fluidDrunkMl),
       durationMin = Value(durationMin),
       sweatRateLPerH = Value(sweatRateLPerH);
  static Insertable<SweatTestRow> custom({
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<DateTime>? syncedAt,
    Expression<bool>? dirty,
    Expression<String>? id,
    Expression<DateTime>? testedAt,
    Expression<double>? weightBeforeKg,
    Expression<double>? weightAfterKg,
    Expression<int>? fluidDrunkMl,
    Expression<int>? urineMl,
    Expression<int>? durationMin,
    Expression<double>? heatIndexC,
    Expression<double>? sweatRateLPerH,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (dirty != null) 'dirty': dirty,
      if (id != null) 'id': id,
      if (testedAt != null) 'tested_at': testedAt,
      if (weightBeforeKg != null) 'weight_before_kg': weightBeforeKg,
      if (weightAfterKg != null) 'weight_after_kg': weightAfterKg,
      if (fluidDrunkMl != null) 'fluid_drunk_ml': fluidDrunkMl,
      if (urineMl != null) 'urine_ml': urineMl,
      if (durationMin != null) 'duration_min': durationMin,
      if (heatIndexC != null) 'heat_index_c': heatIndexC,
      if (sweatRateLPerH != null) 'sweat_rate_l_per_h': sweatRateLPerH,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SweatTestsCompanion copyWith({
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<DateTime?>? syncedAt,
    Value<bool>? dirty,
    Value<String>? id,
    Value<DateTime>? testedAt,
    Value<double>? weightBeforeKg,
    Value<double>? weightAfterKg,
    Value<int>? fluidDrunkMl,
    Value<int>? urineMl,
    Value<int>? durationMin,
    Value<double?>? heatIndexC,
    Value<double>? sweatRateLPerH,
    Value<int>? rowid,
  }) {
    return SweatTestsCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncedAt: syncedAt ?? this.syncedAt,
      dirty: dirty ?? this.dirty,
      id: id ?? this.id,
      testedAt: testedAt ?? this.testedAt,
      weightBeforeKg: weightBeforeKg ?? this.weightBeforeKg,
      weightAfterKg: weightAfterKg ?? this.weightAfterKg,
      fluidDrunkMl: fluidDrunkMl ?? this.fluidDrunkMl,
      urineMl: urineMl ?? this.urineMl,
      durationMin: durationMin ?? this.durationMin,
      heatIndexC: heatIndexC ?? this.heatIndexC,
      sweatRateLPerH: sweatRateLPerH ?? this.sweatRateLPerH,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (testedAt.present) {
      map['tested_at'] = Variable<DateTime>(testedAt.value);
    }
    if (weightBeforeKg.present) {
      map['weight_before_kg'] = Variable<double>(weightBeforeKg.value);
    }
    if (weightAfterKg.present) {
      map['weight_after_kg'] = Variable<double>(weightAfterKg.value);
    }
    if (fluidDrunkMl.present) {
      map['fluid_drunk_ml'] = Variable<int>(fluidDrunkMl.value);
    }
    if (urineMl.present) {
      map['urine_ml'] = Variable<int>(urineMl.value);
    }
    if (durationMin.present) {
      map['duration_min'] = Variable<int>(durationMin.value);
    }
    if (heatIndexC.present) {
      map['heat_index_c'] = Variable<double>(heatIndexC.value);
    }
    if (sweatRateLPerH.present) {
      map['sweat_rate_l_per_h'] = Variable<double>(sweatRateLPerH.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SweatTestsCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('testedAt: $testedAt, ')
          ..write('weightBeforeKg: $weightBeforeKg, ')
          ..write('weightAfterKg: $weightAfterKg, ')
          ..write('fluidDrunkMl: $fluidDrunkMl, ')
          ..write('urineMl: $urineMl, ')
          ..write('durationMin: $durationMin, ')
          ..write('heatIndexC: $heatIndexC, ')
          ..write('sweatRateLPerH: $sweatRateLPerH, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FoodsTable extends Foods with TableInfo<$FoodsTable, FoodRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FoodsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
    'synced_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _builtInMeta = const VerificationMeta(
    'builtIn',
  );
  @override
  late final GeneratedColumn<bool> builtIn = GeneratedColumn<bool>(
    'built_in',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("built_in" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameTlMeta = const VerificationMeta('nameTl');
  @override
  late final GeneratedColumn<String> nameTl = GeneratedColumn<String>(
    'name_tl',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _portionLabelMeta = const VerificationMeta(
    'portionLabel',
  );
  @override
  late final GeneratedColumn<String> portionLabel = GeneratedColumn<String>(
    'portion_label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _portionLabelTlMeta = const VerificationMeta(
    'portionLabelTl',
  );
  @override
  late final GeneratedColumn<String> portionLabelTl = GeneratedColumn<String>(
    'portion_label_tl',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _carbsGMeta = const VerificationMeta('carbsG');
  @override
  late final GeneratedColumn<double> carbsG = GeneratedColumn<double>(
    'carbs_g',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sodiumMgMeta = const VerificationMeta(
    'sodiumMg',
  );
  @override
  late final GeneratedColumn<int> sodiumMg = GeneratedColumn<int>(
    'sodium_mg',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _fluidMlMeta = const VerificationMeta(
    'fluidMl',
  );
  @override
  late final GeneratedColumn<int> fluidMl = GeneratedColumn<int>(
    'fluid_ml',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDrinkMeta = const VerificationMeta(
    'isDrink',
  );
  @override
  late final GeneratedColumn<bool> isDrink = GeneratedColumn<bool>(
    'is_drink',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_drink" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    builtIn,
    name,
    nameTl,
    portionLabel,
    portionLabelTl,
    carbsG,
    sodiumMg,
    fluidMl,
    isDrink,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'foods';
  @override
  VerificationContext validateIntegrity(
    Insertable<FoodRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('built_in')) {
      context.handle(
        _builtInMeta,
        builtIn.isAcceptableOrUnknown(data['built_in']!, _builtInMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('name_tl')) {
      context.handle(
        _nameTlMeta,
        nameTl.isAcceptableOrUnknown(data['name_tl']!, _nameTlMeta),
      );
    }
    if (data.containsKey('portion_label')) {
      context.handle(
        _portionLabelMeta,
        portionLabel.isAcceptableOrUnknown(
          data['portion_label']!,
          _portionLabelMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_portionLabelMeta);
    }
    if (data.containsKey('portion_label_tl')) {
      context.handle(
        _portionLabelTlMeta,
        portionLabelTl.isAcceptableOrUnknown(
          data['portion_label_tl']!,
          _portionLabelTlMeta,
        ),
      );
    }
    if (data.containsKey('carbs_g')) {
      context.handle(
        _carbsGMeta,
        carbsG.isAcceptableOrUnknown(data['carbs_g']!, _carbsGMeta),
      );
    } else if (isInserting) {
      context.missing(_carbsGMeta);
    }
    if (data.containsKey('sodium_mg')) {
      context.handle(
        _sodiumMgMeta,
        sodiumMg.isAcceptableOrUnknown(data['sodium_mg']!, _sodiumMgMeta),
      );
    }
    if (data.containsKey('fluid_ml')) {
      context.handle(
        _fluidMlMeta,
        fluidMl.isAcceptableOrUnknown(data['fluid_ml']!, _fluidMlMeta),
      );
    }
    if (data.containsKey('is_drink')) {
      context.handle(
        _isDrinkMeta,
        isDrink.isAcceptableOrUnknown(data['is_drink']!, _isDrinkMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FoodRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FoodRow(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}synced_at'],
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      builtIn: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}built_in'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      nameTl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_tl'],
      ),
      portionLabel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}portion_label'],
      )!,
      portionLabelTl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}portion_label_tl'],
      ),
      carbsG: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}carbs_g'],
      )!,
      sodiumMg: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sodium_mg'],
      )!,
      fluidMl: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fluid_ml'],
      )!,
      isDrink: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_drink'],
      )!,
    );
  }

  @override
  $FoodsTable createAlias(String alias) {
    return $FoodsTable(attachedDatabase, alias);
  }
}

class FoodRow extends DataClass implements Insertable<FoodRow> {
  /// When the row was last edited on a phone. The newest edit wins.
  final DateTime updatedAt;

  /// Soft delete: the row stays so the deletion itself can sync.
  final DateTime? deletedAt;

  /// The server's stamp from the last time this row was pulled or pushed.
  final DateTime? syncedAt;

  /// Local only: true while the row has an edit the server has not seen.
  final bool dirty;
  final String id;
  final bool builtIn;
  final String name;
  final String? nameTl;
  final String portionLabel;
  final String? portionLabelTl;
  final double carbsG;
  final int sodiumMg;
  final int fluidMl;
  final bool isDrink;
  const FoodRow({
    required this.updatedAt,
    this.deletedAt,
    this.syncedAt,
    required this.dirty,
    required this.id,
    required this.builtIn,
    required this.name,
    this.nameTl,
    required this.portionLabel,
    this.portionLabelTl,
    required this.carbsG,
    required this.sodiumMg,
    required this.fluidMl,
    required this.isDrink,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<DateTime>(syncedAt);
    }
    map['dirty'] = Variable<bool>(dirty);
    map['id'] = Variable<String>(id);
    map['built_in'] = Variable<bool>(builtIn);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || nameTl != null) {
      map['name_tl'] = Variable<String>(nameTl);
    }
    map['portion_label'] = Variable<String>(portionLabel);
    if (!nullToAbsent || portionLabelTl != null) {
      map['portion_label_tl'] = Variable<String>(portionLabelTl);
    }
    map['carbs_g'] = Variable<double>(carbsG);
    map['sodium_mg'] = Variable<int>(sodiumMg);
    map['fluid_ml'] = Variable<int>(fluidMl);
    map['is_drink'] = Variable<bool>(isDrink);
    return map;
  }

  FoodsCompanion toCompanion(bool nullToAbsent) {
    return FoodsCompanion(
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
      dirty: Value(dirty),
      id: Value(id),
      builtIn: Value(builtIn),
      name: Value(name),
      nameTl: nameTl == null && nullToAbsent
          ? const Value.absent()
          : Value(nameTl),
      portionLabel: Value(portionLabel),
      portionLabelTl: portionLabelTl == null && nullToAbsent
          ? const Value.absent()
          : Value(portionLabelTl),
      carbsG: Value(carbsG),
      sodiumMg: Value(sodiumMg),
      fluidMl: Value(fluidMl),
      isDrink: Value(isDrink),
    );
  }

  factory FoodRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FoodRow(
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      syncedAt: serializer.fromJson<DateTime?>(json['syncedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
      id: serializer.fromJson<String>(json['id']),
      builtIn: serializer.fromJson<bool>(json['builtIn']),
      name: serializer.fromJson<String>(json['name']),
      nameTl: serializer.fromJson<String?>(json['nameTl']),
      portionLabel: serializer.fromJson<String>(json['portionLabel']),
      portionLabelTl: serializer.fromJson<String?>(json['portionLabelTl']),
      carbsG: serializer.fromJson<double>(json['carbsG']),
      sodiumMg: serializer.fromJson<int>(json['sodiumMg']),
      fluidMl: serializer.fromJson<int>(json['fluidMl']),
      isDrink: serializer.fromJson<bool>(json['isDrink']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'syncedAt': serializer.toJson<DateTime?>(syncedAt),
      'dirty': serializer.toJson<bool>(dirty),
      'id': serializer.toJson<String>(id),
      'builtIn': serializer.toJson<bool>(builtIn),
      'name': serializer.toJson<String>(name),
      'nameTl': serializer.toJson<String?>(nameTl),
      'portionLabel': serializer.toJson<String>(portionLabel),
      'portionLabelTl': serializer.toJson<String?>(portionLabelTl),
      'carbsG': serializer.toJson<double>(carbsG),
      'sodiumMg': serializer.toJson<int>(sodiumMg),
      'fluidMl': serializer.toJson<int>(fluidMl),
      'isDrink': serializer.toJson<bool>(isDrink),
    };
  }

  FoodRow copyWith({
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<DateTime?> syncedAt = const Value.absent(),
    bool? dirty,
    String? id,
    bool? builtIn,
    String? name,
    Value<String?> nameTl = const Value.absent(),
    String? portionLabel,
    Value<String?> portionLabelTl = const Value.absent(),
    double? carbsG,
    int? sodiumMg,
    int? fluidMl,
    bool? isDrink,
  }) => FoodRow(
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
    dirty: dirty ?? this.dirty,
    id: id ?? this.id,
    builtIn: builtIn ?? this.builtIn,
    name: name ?? this.name,
    nameTl: nameTl.present ? nameTl.value : this.nameTl,
    portionLabel: portionLabel ?? this.portionLabel,
    portionLabelTl: portionLabelTl.present
        ? portionLabelTl.value
        : this.portionLabelTl,
    carbsG: carbsG ?? this.carbsG,
    sodiumMg: sodiumMg ?? this.sodiumMg,
    fluidMl: fluidMl ?? this.fluidMl,
    isDrink: isDrink ?? this.isDrink,
  );
  FoodRow copyWithCompanion(FoodsCompanion data) {
    return FoodRow(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
      id: data.id.present ? data.id.value : this.id,
      builtIn: data.builtIn.present ? data.builtIn.value : this.builtIn,
      name: data.name.present ? data.name.value : this.name,
      nameTl: data.nameTl.present ? data.nameTl.value : this.nameTl,
      portionLabel: data.portionLabel.present
          ? data.portionLabel.value
          : this.portionLabel,
      portionLabelTl: data.portionLabelTl.present
          ? data.portionLabelTl.value
          : this.portionLabelTl,
      carbsG: data.carbsG.present ? data.carbsG.value : this.carbsG,
      sodiumMg: data.sodiumMg.present ? data.sodiumMg.value : this.sodiumMg,
      fluidMl: data.fluidMl.present ? data.fluidMl.value : this.fluidMl,
      isDrink: data.isDrink.present ? data.isDrink.value : this.isDrink,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FoodRow(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('builtIn: $builtIn, ')
          ..write('name: $name, ')
          ..write('nameTl: $nameTl, ')
          ..write('portionLabel: $portionLabel, ')
          ..write('portionLabelTl: $portionLabelTl, ')
          ..write('carbsG: $carbsG, ')
          ..write('sodiumMg: $sodiumMg, ')
          ..write('fluidMl: $fluidMl, ')
          ..write('isDrink: $isDrink')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    builtIn,
    name,
    nameTl,
    portionLabel,
    portionLabelTl,
    carbsG,
    sodiumMg,
    fluidMl,
    isDrink,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FoodRow &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.syncedAt == this.syncedAt &&
          other.dirty == this.dirty &&
          other.id == this.id &&
          other.builtIn == this.builtIn &&
          other.name == this.name &&
          other.nameTl == this.nameTl &&
          other.portionLabel == this.portionLabel &&
          other.portionLabelTl == this.portionLabelTl &&
          other.carbsG == this.carbsG &&
          other.sodiumMg == this.sodiumMg &&
          other.fluidMl == this.fluidMl &&
          other.isDrink == this.isDrink);
}

class FoodsCompanion extends UpdateCompanion<FoodRow> {
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<DateTime?> syncedAt;
  final Value<bool> dirty;
  final Value<String> id;
  final Value<bool> builtIn;
  final Value<String> name;
  final Value<String?> nameTl;
  final Value<String> portionLabel;
  final Value<String?> portionLabelTl;
  final Value<double> carbsG;
  final Value<int> sodiumMg;
  final Value<int> fluidMl;
  final Value<bool> isDrink;
  final Value<int> rowid;
  const FoodsCompanion({
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.id = const Value.absent(),
    this.builtIn = const Value.absent(),
    this.name = const Value.absent(),
    this.nameTl = const Value.absent(),
    this.portionLabel = const Value.absent(),
    this.portionLabelTl = const Value.absent(),
    this.carbsG = const Value.absent(),
    this.sodiumMg = const Value.absent(),
    this.fluidMl = const Value.absent(),
    this.isDrink = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FoodsCompanion.insert({
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    required String id,
    this.builtIn = const Value.absent(),
    required String name,
    this.nameTl = const Value.absent(),
    required String portionLabel,
    this.portionLabelTl = const Value.absent(),
    required double carbsG,
    this.sodiumMg = const Value.absent(),
    this.fluidMl = const Value.absent(),
    this.isDrink = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : updatedAt = Value(updatedAt),
       id = Value(id),
       name = Value(name),
       portionLabel = Value(portionLabel),
       carbsG = Value(carbsG);
  static Insertable<FoodRow> custom({
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<DateTime>? syncedAt,
    Expression<bool>? dirty,
    Expression<String>? id,
    Expression<bool>? builtIn,
    Expression<String>? name,
    Expression<String>? nameTl,
    Expression<String>? portionLabel,
    Expression<String>? portionLabelTl,
    Expression<double>? carbsG,
    Expression<int>? sodiumMg,
    Expression<int>? fluidMl,
    Expression<bool>? isDrink,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (dirty != null) 'dirty': dirty,
      if (id != null) 'id': id,
      if (builtIn != null) 'built_in': builtIn,
      if (name != null) 'name': name,
      if (nameTl != null) 'name_tl': nameTl,
      if (portionLabel != null) 'portion_label': portionLabel,
      if (portionLabelTl != null) 'portion_label_tl': portionLabelTl,
      if (carbsG != null) 'carbs_g': carbsG,
      if (sodiumMg != null) 'sodium_mg': sodiumMg,
      if (fluidMl != null) 'fluid_ml': fluidMl,
      if (isDrink != null) 'is_drink': isDrink,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FoodsCompanion copyWith({
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<DateTime?>? syncedAt,
    Value<bool>? dirty,
    Value<String>? id,
    Value<bool>? builtIn,
    Value<String>? name,
    Value<String?>? nameTl,
    Value<String>? portionLabel,
    Value<String?>? portionLabelTl,
    Value<double>? carbsG,
    Value<int>? sodiumMg,
    Value<int>? fluidMl,
    Value<bool>? isDrink,
    Value<int>? rowid,
  }) {
    return FoodsCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncedAt: syncedAt ?? this.syncedAt,
      dirty: dirty ?? this.dirty,
      id: id ?? this.id,
      builtIn: builtIn ?? this.builtIn,
      name: name ?? this.name,
      nameTl: nameTl ?? this.nameTl,
      portionLabel: portionLabel ?? this.portionLabel,
      portionLabelTl: portionLabelTl ?? this.portionLabelTl,
      carbsG: carbsG ?? this.carbsG,
      sodiumMg: sodiumMg ?? this.sodiumMg,
      fluidMl: fluidMl ?? this.fluidMl,
      isDrink: isDrink ?? this.isDrink,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (builtIn.present) {
      map['built_in'] = Variable<bool>(builtIn.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (nameTl.present) {
      map['name_tl'] = Variable<String>(nameTl.value);
    }
    if (portionLabel.present) {
      map['portion_label'] = Variable<String>(portionLabel.value);
    }
    if (portionLabelTl.present) {
      map['portion_label_tl'] = Variable<String>(portionLabelTl.value);
    }
    if (carbsG.present) {
      map['carbs_g'] = Variable<double>(carbsG.value);
    }
    if (sodiumMg.present) {
      map['sodium_mg'] = Variable<int>(sodiumMg.value);
    }
    if (fluidMl.present) {
      map['fluid_ml'] = Variable<int>(fluidMl.value);
    }
    if (isDrink.present) {
      map['is_drink'] = Variable<bool>(isDrink.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FoodsCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('builtIn: $builtIn, ')
          ..write('name: $name, ')
          ..write('nameTl: $nameTl, ')
          ..write('portionLabel: $portionLabel, ')
          ..write('portionLabelTl: $portionLabelTl, ')
          ..write('carbsG: $carbsG, ')
          ..write('sodiumMg: $sodiumMg, ')
          ..write('fluidMl: $fluidMl, ')
          ..write('isDrink: $isDrink, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RidePlansTable extends RidePlans
    with TableInfo<$RidePlansTable, RidePlanRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RidePlansTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
    'synced_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _distanceKmMeta = const VerificationMeta(
    'distanceKm',
  );
  @override
  late final GeneratedColumn<double> distanceKm = GeneratedColumn<double>(
    'distance_km',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _climbMMeta = const VerificationMeta('climbM');
  @override
  late final GeneratedColumn<int> climbM = GeneratedColumn<int>(
    'climb_m',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _plannedDurationMinMeta =
      const VerificationMeta('plannedDurationMin');
  @override
  late final GeneratedColumn<int> plannedDurationMin = GeneratedColumn<int>(
    'planned_duration_min',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startTimeMeta = const VerificationMeta(
    'startTime',
  );
  @override
  late final GeneratedColumn<DateTime> startTime = GeneratedColumn<DateTime>(
    'start_time',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _intensityMeta = const VerificationMeta(
    'intensity',
  );
  @override
  late final GeneratedColumn<String> intensity = GeneratedColumn<String>(
    'intensity',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bottlesMeta = const VerificationMeta(
    'bottles',
  );
  @override
  late final GeneratedColumn<int> bottles = GeneratedColumn<int>(
    'bottles',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bottleMlMeta = const VerificationMeta(
    'bottleMl',
  );
  @override
  late final GeneratedColumn<int> bottleMl = GeneratedColumn<int>(
    'bottle_ml',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _heatIndexCMeta = const VerificationMeta(
    'heatIndexC',
  );
  @override
  late final GeneratedColumn<double> heatIndexC = GeneratedColumn<double>(
    'heat_index_c',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _heatBandMeta = const VerificationMeta(
    'heatBand',
  );
  @override
  late final GeneratedColumn<String> heatBand = GeneratedColumn<String>(
    'heat_band',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _carbTargetGPerHMeta = const VerificationMeta(
    'carbTargetGPerH',
  );
  @override
  late final GeneratedColumn<int> carbTargetGPerH = GeneratedColumn<int>(
    'carb_target_g_per_h',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fluidTargetMlPerHMeta = const VerificationMeta(
    'fluidTargetMlPerH',
  );
  @override
  late final GeneratedColumn<int> fluidTargetMlPerH = GeneratedColumn<int>(
    'fluid_target_ml_per_h',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weatherLatMeta = const VerificationMeta(
    'weatherLat',
  );
  @override
  late final GeneratedColumn<double> weatherLat = GeneratedColumn<double>(
    'weather_lat',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _weatherLonMeta = const VerificationMeta(
    'weatherLon',
  );
  @override
  late final GeneratedColumn<double> weatherLon = GeneratedColumn<double>(
    'weather_lon',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _heatForecastMeta = const VerificationMeta(
    'heatForecast',
  );
  @override
  late final GeneratedColumn<String> heatForecast = GeneratedColumn<String>(
    'heat_forecast',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _routeProfileMeta = const VerificationMeta(
    'routeProfile',
  );
  @override
  late final GeneratedColumn<String> routeProfile = GeneratedColumn<String>(
    'route_profile',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    name,
    distanceKm,
    climbM,
    plannedDurationMin,
    startTime,
    intensity,
    bottles,
    bottleMl,
    heatIndexC,
    heatBand,
    carbTargetGPerH,
    fluidTargetMlPerH,
    weatherLat,
    weatherLon,
    heatForecast,
    routeProfile,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ride_plans';
  @override
  VerificationContext validateIntegrity(
    Insertable<RidePlanRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('distance_km')) {
      context.handle(
        _distanceKmMeta,
        distanceKm.isAcceptableOrUnknown(data['distance_km']!, _distanceKmMeta),
      );
    } else if (isInserting) {
      context.missing(_distanceKmMeta);
    }
    if (data.containsKey('climb_m')) {
      context.handle(
        _climbMMeta,
        climbM.isAcceptableOrUnknown(data['climb_m']!, _climbMMeta),
      );
    } else if (isInserting) {
      context.missing(_climbMMeta);
    }
    if (data.containsKey('planned_duration_min')) {
      context.handle(
        _plannedDurationMinMeta,
        plannedDurationMin.isAcceptableOrUnknown(
          data['planned_duration_min']!,
          _plannedDurationMinMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_plannedDurationMinMeta);
    }
    if (data.containsKey('start_time')) {
      context.handle(
        _startTimeMeta,
        startTime.isAcceptableOrUnknown(data['start_time']!, _startTimeMeta),
      );
    } else if (isInserting) {
      context.missing(_startTimeMeta);
    }
    if (data.containsKey('intensity')) {
      context.handle(
        _intensityMeta,
        intensity.isAcceptableOrUnknown(data['intensity']!, _intensityMeta),
      );
    } else if (isInserting) {
      context.missing(_intensityMeta);
    }
    if (data.containsKey('bottles')) {
      context.handle(
        _bottlesMeta,
        bottles.isAcceptableOrUnknown(data['bottles']!, _bottlesMeta),
      );
    } else if (isInserting) {
      context.missing(_bottlesMeta);
    }
    if (data.containsKey('bottle_ml')) {
      context.handle(
        _bottleMlMeta,
        bottleMl.isAcceptableOrUnknown(data['bottle_ml']!, _bottleMlMeta),
      );
    } else if (isInserting) {
      context.missing(_bottleMlMeta);
    }
    if (data.containsKey('heat_index_c')) {
      context.handle(
        _heatIndexCMeta,
        heatIndexC.isAcceptableOrUnknown(
          data['heat_index_c']!,
          _heatIndexCMeta,
        ),
      );
    }
    if (data.containsKey('heat_band')) {
      context.handle(
        _heatBandMeta,
        heatBand.isAcceptableOrUnknown(data['heat_band']!, _heatBandMeta),
      );
    }
    if (data.containsKey('carb_target_g_per_h')) {
      context.handle(
        _carbTargetGPerHMeta,
        carbTargetGPerH.isAcceptableOrUnknown(
          data['carb_target_g_per_h']!,
          _carbTargetGPerHMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_carbTargetGPerHMeta);
    }
    if (data.containsKey('fluid_target_ml_per_h')) {
      context.handle(
        _fluidTargetMlPerHMeta,
        fluidTargetMlPerH.isAcceptableOrUnknown(
          data['fluid_target_ml_per_h']!,
          _fluidTargetMlPerHMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fluidTargetMlPerHMeta);
    }
    if (data.containsKey('weather_lat')) {
      context.handle(
        _weatherLatMeta,
        weatherLat.isAcceptableOrUnknown(data['weather_lat']!, _weatherLatMeta),
      );
    }
    if (data.containsKey('weather_lon')) {
      context.handle(
        _weatherLonMeta,
        weatherLon.isAcceptableOrUnknown(data['weather_lon']!, _weatherLonMeta),
      );
    }
    if (data.containsKey('heat_forecast')) {
      context.handle(
        _heatForecastMeta,
        heatForecast.isAcceptableOrUnknown(
          data['heat_forecast']!,
          _heatForecastMeta,
        ),
      );
    }
    if (data.containsKey('route_profile')) {
      context.handle(
        _routeProfileMeta,
        routeProfile.isAcceptableOrUnknown(
          data['route_profile']!,
          _routeProfileMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RidePlanRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RidePlanRow(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}synced_at'],
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      distanceKm: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_km'],
      )!,
      climbM: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}climb_m'],
      )!,
      plannedDurationMin: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}planned_duration_min'],
      )!,
      startTime: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}start_time'],
      )!,
      intensity: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}intensity'],
      )!,
      bottles: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bottles'],
      )!,
      bottleMl: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bottle_ml'],
      )!,
      heatIndexC: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}heat_index_c'],
      ),
      heatBand: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}heat_band'],
      ),
      carbTargetGPerH: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}carb_target_g_per_h'],
      )!,
      fluidTargetMlPerH: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fluid_target_ml_per_h'],
      )!,
      weatherLat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}weather_lat'],
      ),
      weatherLon: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}weather_lon'],
      ),
      heatForecast: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}heat_forecast'],
      ),
      routeProfile: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}route_profile'],
      ),
    );
  }

  @override
  $RidePlansTable createAlias(String alias) {
    return $RidePlansTable(attachedDatabase, alias);
  }
}

class RidePlanRow extends DataClass implements Insertable<RidePlanRow> {
  /// When the row was last edited on a phone. The newest edit wins.
  final DateTime updatedAt;

  /// Soft delete: the row stays so the deletion itself can sync.
  final DateTime? deletedAt;

  /// The server's stamp from the last time this row was pulled or pushed.
  final DateTime? syncedAt;

  /// Local only: true while the row has an edit the server has not seen.
  final bool dirty;
  final String id;
  final String name;
  final double distanceKm;
  final int climbM;
  final int plannedDurationMin;
  final DateTime startTime;
  final String intensity;
  final int bottles;
  final int bottleMl;
  final double? heatIndexC;
  final String? heatBand;
  final int carbTargetGPerH;
  final int fluidTargetMlPerH;

  /// Where the forecast was asked for, to one decimal place (about 11 km).
  final double? weatherLat;
  final double? weatherLon;

  /// JSON: the hourly heat-index forecast as offsets from [startTime].
  final String? heatForecast;

  /// JSON: distance and elevation only. Never coordinates.
  final String? routeProfile;
  const RidePlanRow({
    required this.updatedAt,
    this.deletedAt,
    this.syncedAt,
    required this.dirty,
    required this.id,
    required this.name,
    required this.distanceKm,
    required this.climbM,
    required this.plannedDurationMin,
    required this.startTime,
    required this.intensity,
    required this.bottles,
    required this.bottleMl,
    this.heatIndexC,
    this.heatBand,
    required this.carbTargetGPerH,
    required this.fluidTargetMlPerH,
    this.weatherLat,
    this.weatherLon,
    this.heatForecast,
    this.routeProfile,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<DateTime>(syncedAt);
    }
    map['dirty'] = Variable<bool>(dirty);
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['distance_km'] = Variable<double>(distanceKm);
    map['climb_m'] = Variable<int>(climbM);
    map['planned_duration_min'] = Variable<int>(plannedDurationMin);
    map['start_time'] = Variable<DateTime>(startTime);
    map['intensity'] = Variable<String>(intensity);
    map['bottles'] = Variable<int>(bottles);
    map['bottle_ml'] = Variable<int>(bottleMl);
    if (!nullToAbsent || heatIndexC != null) {
      map['heat_index_c'] = Variable<double>(heatIndexC);
    }
    if (!nullToAbsent || heatBand != null) {
      map['heat_band'] = Variable<String>(heatBand);
    }
    map['carb_target_g_per_h'] = Variable<int>(carbTargetGPerH);
    map['fluid_target_ml_per_h'] = Variable<int>(fluidTargetMlPerH);
    if (!nullToAbsent || weatherLat != null) {
      map['weather_lat'] = Variable<double>(weatherLat);
    }
    if (!nullToAbsent || weatherLon != null) {
      map['weather_lon'] = Variable<double>(weatherLon);
    }
    if (!nullToAbsent || heatForecast != null) {
      map['heat_forecast'] = Variable<String>(heatForecast);
    }
    if (!nullToAbsent || routeProfile != null) {
      map['route_profile'] = Variable<String>(routeProfile);
    }
    return map;
  }

  RidePlansCompanion toCompanion(bool nullToAbsent) {
    return RidePlansCompanion(
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
      dirty: Value(dirty),
      id: Value(id),
      name: Value(name),
      distanceKm: Value(distanceKm),
      climbM: Value(climbM),
      plannedDurationMin: Value(plannedDurationMin),
      startTime: Value(startTime),
      intensity: Value(intensity),
      bottles: Value(bottles),
      bottleMl: Value(bottleMl),
      heatIndexC: heatIndexC == null && nullToAbsent
          ? const Value.absent()
          : Value(heatIndexC),
      heatBand: heatBand == null && nullToAbsent
          ? const Value.absent()
          : Value(heatBand),
      carbTargetGPerH: Value(carbTargetGPerH),
      fluidTargetMlPerH: Value(fluidTargetMlPerH),
      weatherLat: weatherLat == null && nullToAbsent
          ? const Value.absent()
          : Value(weatherLat),
      weatherLon: weatherLon == null && nullToAbsent
          ? const Value.absent()
          : Value(weatherLon),
      heatForecast: heatForecast == null && nullToAbsent
          ? const Value.absent()
          : Value(heatForecast),
      routeProfile: routeProfile == null && nullToAbsent
          ? const Value.absent()
          : Value(routeProfile),
    );
  }

  factory RidePlanRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RidePlanRow(
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      syncedAt: serializer.fromJson<DateTime?>(json['syncedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      distanceKm: serializer.fromJson<double>(json['distanceKm']),
      climbM: serializer.fromJson<int>(json['climbM']),
      plannedDurationMin: serializer.fromJson<int>(json['plannedDurationMin']),
      startTime: serializer.fromJson<DateTime>(json['startTime']),
      intensity: serializer.fromJson<String>(json['intensity']),
      bottles: serializer.fromJson<int>(json['bottles']),
      bottleMl: serializer.fromJson<int>(json['bottleMl']),
      heatIndexC: serializer.fromJson<double?>(json['heatIndexC']),
      heatBand: serializer.fromJson<String?>(json['heatBand']),
      carbTargetGPerH: serializer.fromJson<int>(json['carbTargetGPerH']),
      fluidTargetMlPerH: serializer.fromJson<int>(json['fluidTargetMlPerH']),
      weatherLat: serializer.fromJson<double?>(json['weatherLat']),
      weatherLon: serializer.fromJson<double?>(json['weatherLon']),
      heatForecast: serializer.fromJson<String?>(json['heatForecast']),
      routeProfile: serializer.fromJson<String?>(json['routeProfile']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'syncedAt': serializer.toJson<DateTime?>(syncedAt),
      'dirty': serializer.toJson<bool>(dirty),
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'distanceKm': serializer.toJson<double>(distanceKm),
      'climbM': serializer.toJson<int>(climbM),
      'plannedDurationMin': serializer.toJson<int>(plannedDurationMin),
      'startTime': serializer.toJson<DateTime>(startTime),
      'intensity': serializer.toJson<String>(intensity),
      'bottles': serializer.toJson<int>(bottles),
      'bottleMl': serializer.toJson<int>(bottleMl),
      'heatIndexC': serializer.toJson<double?>(heatIndexC),
      'heatBand': serializer.toJson<String?>(heatBand),
      'carbTargetGPerH': serializer.toJson<int>(carbTargetGPerH),
      'fluidTargetMlPerH': serializer.toJson<int>(fluidTargetMlPerH),
      'weatherLat': serializer.toJson<double?>(weatherLat),
      'weatherLon': serializer.toJson<double?>(weatherLon),
      'heatForecast': serializer.toJson<String?>(heatForecast),
      'routeProfile': serializer.toJson<String?>(routeProfile),
    };
  }

  RidePlanRow copyWith({
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<DateTime?> syncedAt = const Value.absent(),
    bool? dirty,
    String? id,
    String? name,
    double? distanceKm,
    int? climbM,
    int? plannedDurationMin,
    DateTime? startTime,
    String? intensity,
    int? bottles,
    int? bottleMl,
    Value<double?> heatIndexC = const Value.absent(),
    Value<String?> heatBand = const Value.absent(),
    int? carbTargetGPerH,
    int? fluidTargetMlPerH,
    Value<double?> weatherLat = const Value.absent(),
    Value<double?> weatherLon = const Value.absent(),
    Value<String?> heatForecast = const Value.absent(),
    Value<String?> routeProfile = const Value.absent(),
  }) => RidePlanRow(
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
    dirty: dirty ?? this.dirty,
    id: id ?? this.id,
    name: name ?? this.name,
    distanceKm: distanceKm ?? this.distanceKm,
    climbM: climbM ?? this.climbM,
    plannedDurationMin: plannedDurationMin ?? this.plannedDurationMin,
    startTime: startTime ?? this.startTime,
    intensity: intensity ?? this.intensity,
    bottles: bottles ?? this.bottles,
    bottleMl: bottleMl ?? this.bottleMl,
    heatIndexC: heatIndexC.present ? heatIndexC.value : this.heatIndexC,
    heatBand: heatBand.present ? heatBand.value : this.heatBand,
    carbTargetGPerH: carbTargetGPerH ?? this.carbTargetGPerH,
    fluidTargetMlPerH: fluidTargetMlPerH ?? this.fluidTargetMlPerH,
    weatherLat: weatherLat.present ? weatherLat.value : this.weatherLat,
    weatherLon: weatherLon.present ? weatherLon.value : this.weatherLon,
    heatForecast: heatForecast.present ? heatForecast.value : this.heatForecast,
    routeProfile: routeProfile.present ? routeProfile.value : this.routeProfile,
  );
  RidePlanRow copyWithCompanion(RidePlansCompanion data) {
    return RidePlanRow(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      distanceKm: data.distanceKm.present
          ? data.distanceKm.value
          : this.distanceKm,
      climbM: data.climbM.present ? data.climbM.value : this.climbM,
      plannedDurationMin: data.plannedDurationMin.present
          ? data.plannedDurationMin.value
          : this.plannedDurationMin,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      intensity: data.intensity.present ? data.intensity.value : this.intensity,
      bottles: data.bottles.present ? data.bottles.value : this.bottles,
      bottleMl: data.bottleMl.present ? data.bottleMl.value : this.bottleMl,
      heatIndexC: data.heatIndexC.present
          ? data.heatIndexC.value
          : this.heatIndexC,
      heatBand: data.heatBand.present ? data.heatBand.value : this.heatBand,
      carbTargetGPerH: data.carbTargetGPerH.present
          ? data.carbTargetGPerH.value
          : this.carbTargetGPerH,
      fluidTargetMlPerH: data.fluidTargetMlPerH.present
          ? data.fluidTargetMlPerH.value
          : this.fluidTargetMlPerH,
      weatherLat: data.weatherLat.present
          ? data.weatherLat.value
          : this.weatherLat,
      weatherLon: data.weatherLon.present
          ? data.weatherLon.value
          : this.weatherLon,
      heatForecast: data.heatForecast.present
          ? data.heatForecast.value
          : this.heatForecast,
      routeProfile: data.routeProfile.present
          ? data.routeProfile.value
          : this.routeProfile,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RidePlanRow(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('distanceKm: $distanceKm, ')
          ..write('climbM: $climbM, ')
          ..write('plannedDurationMin: $plannedDurationMin, ')
          ..write('startTime: $startTime, ')
          ..write('intensity: $intensity, ')
          ..write('bottles: $bottles, ')
          ..write('bottleMl: $bottleMl, ')
          ..write('heatIndexC: $heatIndexC, ')
          ..write('heatBand: $heatBand, ')
          ..write('carbTargetGPerH: $carbTargetGPerH, ')
          ..write('fluidTargetMlPerH: $fluidTargetMlPerH, ')
          ..write('weatherLat: $weatherLat, ')
          ..write('weatherLon: $weatherLon, ')
          ..write('heatForecast: $heatForecast, ')
          ..write('routeProfile: $routeProfile')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    name,
    distanceKm,
    climbM,
    plannedDurationMin,
    startTime,
    intensity,
    bottles,
    bottleMl,
    heatIndexC,
    heatBand,
    carbTargetGPerH,
    fluidTargetMlPerH,
    weatherLat,
    weatherLon,
    heatForecast,
    routeProfile,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RidePlanRow &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.syncedAt == this.syncedAt &&
          other.dirty == this.dirty &&
          other.id == this.id &&
          other.name == this.name &&
          other.distanceKm == this.distanceKm &&
          other.climbM == this.climbM &&
          other.plannedDurationMin == this.plannedDurationMin &&
          other.startTime == this.startTime &&
          other.intensity == this.intensity &&
          other.bottles == this.bottles &&
          other.bottleMl == this.bottleMl &&
          other.heatIndexC == this.heatIndexC &&
          other.heatBand == this.heatBand &&
          other.carbTargetGPerH == this.carbTargetGPerH &&
          other.fluidTargetMlPerH == this.fluidTargetMlPerH &&
          other.weatherLat == this.weatherLat &&
          other.weatherLon == this.weatherLon &&
          other.heatForecast == this.heatForecast &&
          other.routeProfile == this.routeProfile);
}

class RidePlansCompanion extends UpdateCompanion<RidePlanRow> {
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<DateTime?> syncedAt;
  final Value<bool> dirty;
  final Value<String> id;
  final Value<String> name;
  final Value<double> distanceKm;
  final Value<int> climbM;
  final Value<int> plannedDurationMin;
  final Value<DateTime> startTime;
  final Value<String> intensity;
  final Value<int> bottles;
  final Value<int> bottleMl;
  final Value<double?> heatIndexC;
  final Value<String?> heatBand;
  final Value<int> carbTargetGPerH;
  final Value<int> fluidTargetMlPerH;
  final Value<double?> weatherLat;
  final Value<double?> weatherLon;
  final Value<String?> heatForecast;
  final Value<String?> routeProfile;
  final Value<int> rowid;
  const RidePlansCompanion({
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.distanceKm = const Value.absent(),
    this.climbM = const Value.absent(),
    this.plannedDurationMin = const Value.absent(),
    this.startTime = const Value.absent(),
    this.intensity = const Value.absent(),
    this.bottles = const Value.absent(),
    this.bottleMl = const Value.absent(),
    this.heatIndexC = const Value.absent(),
    this.heatBand = const Value.absent(),
    this.carbTargetGPerH = const Value.absent(),
    this.fluidTargetMlPerH = const Value.absent(),
    this.weatherLat = const Value.absent(),
    this.weatherLon = const Value.absent(),
    this.heatForecast = const Value.absent(),
    this.routeProfile = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RidePlansCompanion.insert({
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    required String id,
    required String name,
    required double distanceKm,
    required int climbM,
    required int plannedDurationMin,
    required DateTime startTime,
    required String intensity,
    required int bottles,
    required int bottleMl,
    this.heatIndexC = const Value.absent(),
    this.heatBand = const Value.absent(),
    required int carbTargetGPerH,
    required int fluidTargetMlPerH,
    this.weatherLat = const Value.absent(),
    this.weatherLon = const Value.absent(),
    this.heatForecast = const Value.absent(),
    this.routeProfile = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : updatedAt = Value(updatedAt),
       id = Value(id),
       name = Value(name),
       distanceKm = Value(distanceKm),
       climbM = Value(climbM),
       plannedDurationMin = Value(plannedDurationMin),
       startTime = Value(startTime),
       intensity = Value(intensity),
       bottles = Value(bottles),
       bottleMl = Value(bottleMl),
       carbTargetGPerH = Value(carbTargetGPerH),
       fluidTargetMlPerH = Value(fluidTargetMlPerH);
  static Insertable<RidePlanRow> custom({
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<DateTime>? syncedAt,
    Expression<bool>? dirty,
    Expression<String>? id,
    Expression<String>? name,
    Expression<double>? distanceKm,
    Expression<int>? climbM,
    Expression<int>? plannedDurationMin,
    Expression<DateTime>? startTime,
    Expression<String>? intensity,
    Expression<int>? bottles,
    Expression<int>? bottleMl,
    Expression<double>? heatIndexC,
    Expression<String>? heatBand,
    Expression<int>? carbTargetGPerH,
    Expression<int>? fluidTargetMlPerH,
    Expression<double>? weatherLat,
    Expression<double>? weatherLon,
    Expression<String>? heatForecast,
    Expression<String>? routeProfile,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (dirty != null) 'dirty': dirty,
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (distanceKm != null) 'distance_km': distanceKm,
      if (climbM != null) 'climb_m': climbM,
      if (plannedDurationMin != null)
        'planned_duration_min': plannedDurationMin,
      if (startTime != null) 'start_time': startTime,
      if (intensity != null) 'intensity': intensity,
      if (bottles != null) 'bottles': bottles,
      if (bottleMl != null) 'bottle_ml': bottleMl,
      if (heatIndexC != null) 'heat_index_c': heatIndexC,
      if (heatBand != null) 'heat_band': heatBand,
      if (carbTargetGPerH != null) 'carb_target_g_per_h': carbTargetGPerH,
      if (fluidTargetMlPerH != null) 'fluid_target_ml_per_h': fluidTargetMlPerH,
      if (weatherLat != null) 'weather_lat': weatherLat,
      if (weatherLon != null) 'weather_lon': weatherLon,
      if (heatForecast != null) 'heat_forecast': heatForecast,
      if (routeProfile != null) 'route_profile': routeProfile,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RidePlansCompanion copyWith({
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<DateTime?>? syncedAt,
    Value<bool>? dirty,
    Value<String>? id,
    Value<String>? name,
    Value<double>? distanceKm,
    Value<int>? climbM,
    Value<int>? plannedDurationMin,
    Value<DateTime>? startTime,
    Value<String>? intensity,
    Value<int>? bottles,
    Value<int>? bottleMl,
    Value<double?>? heatIndexC,
    Value<String?>? heatBand,
    Value<int>? carbTargetGPerH,
    Value<int>? fluidTargetMlPerH,
    Value<double?>? weatherLat,
    Value<double?>? weatherLon,
    Value<String?>? heatForecast,
    Value<String?>? routeProfile,
    Value<int>? rowid,
  }) {
    return RidePlansCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncedAt: syncedAt ?? this.syncedAt,
      dirty: dirty ?? this.dirty,
      id: id ?? this.id,
      name: name ?? this.name,
      distanceKm: distanceKm ?? this.distanceKm,
      climbM: climbM ?? this.climbM,
      plannedDurationMin: plannedDurationMin ?? this.plannedDurationMin,
      startTime: startTime ?? this.startTime,
      intensity: intensity ?? this.intensity,
      bottles: bottles ?? this.bottles,
      bottleMl: bottleMl ?? this.bottleMl,
      heatIndexC: heatIndexC ?? this.heatIndexC,
      heatBand: heatBand ?? this.heatBand,
      carbTargetGPerH: carbTargetGPerH ?? this.carbTargetGPerH,
      fluidTargetMlPerH: fluidTargetMlPerH ?? this.fluidTargetMlPerH,
      weatherLat: weatherLat ?? this.weatherLat,
      weatherLon: weatherLon ?? this.weatherLon,
      heatForecast: heatForecast ?? this.heatForecast,
      routeProfile: routeProfile ?? this.routeProfile,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (distanceKm.present) {
      map['distance_km'] = Variable<double>(distanceKm.value);
    }
    if (climbM.present) {
      map['climb_m'] = Variable<int>(climbM.value);
    }
    if (plannedDurationMin.present) {
      map['planned_duration_min'] = Variable<int>(plannedDurationMin.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<DateTime>(startTime.value);
    }
    if (intensity.present) {
      map['intensity'] = Variable<String>(intensity.value);
    }
    if (bottles.present) {
      map['bottles'] = Variable<int>(bottles.value);
    }
    if (bottleMl.present) {
      map['bottle_ml'] = Variable<int>(bottleMl.value);
    }
    if (heatIndexC.present) {
      map['heat_index_c'] = Variable<double>(heatIndexC.value);
    }
    if (heatBand.present) {
      map['heat_band'] = Variable<String>(heatBand.value);
    }
    if (carbTargetGPerH.present) {
      map['carb_target_g_per_h'] = Variable<int>(carbTargetGPerH.value);
    }
    if (fluidTargetMlPerH.present) {
      map['fluid_target_ml_per_h'] = Variable<int>(fluidTargetMlPerH.value);
    }
    if (weatherLat.present) {
      map['weather_lat'] = Variable<double>(weatherLat.value);
    }
    if (weatherLon.present) {
      map['weather_lon'] = Variable<double>(weatherLon.value);
    }
    if (heatForecast.present) {
      map['heat_forecast'] = Variable<String>(heatForecast.value);
    }
    if (routeProfile.present) {
      map['route_profile'] = Variable<String>(routeProfile.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RidePlansCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('distanceKm: $distanceKm, ')
          ..write('climbM: $climbM, ')
          ..write('plannedDurationMin: $plannedDurationMin, ')
          ..write('startTime: $startTime, ')
          ..write('intensity: $intensity, ')
          ..write('bottles: $bottles, ')
          ..write('bottleMl: $bottleMl, ')
          ..write('heatIndexC: $heatIndexC, ')
          ..write('heatBand: $heatBand, ')
          ..write('carbTargetGPerH: $carbTargetGPerH, ')
          ..write('fluidTargetMlPerH: $fluidTargetMlPerH, ')
          ..write('weatherLat: $weatherLat, ')
          ..write('weatherLon: $weatherLon, ')
          ..write('heatForecast: $heatForecast, ')
          ..write('routeProfile: $routeProfile, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlanItemsTable extends PlanItems
    with TableInfo<$PlanItemsTable, PlanItemRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlanItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
    'synced_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _planIdMeta = const VerificationMeta('planId');
  @override
  late final GeneratedColumn<String> planId = GeneratedColumn<String>(
    'plan_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _foodIdMeta = const VerificationMeta('foodId');
  @override
  late final GeneratedColumn<String> foodId = GeneratedColumn<String>(
    'food_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _quantityMeta = const VerificationMeta(
    'quantity',
  );
  @override
  late final GeneratedColumn<double> quantity = GeneratedColumn<double>(
    'quantity',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    planId,
    foodId,
    quantity,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plan_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlanItemRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('plan_id')) {
      context.handle(
        _planIdMeta,
        planId.isAcceptableOrUnknown(data['plan_id']!, _planIdMeta),
      );
    } else if (isInserting) {
      context.missing(_planIdMeta);
    }
    if (data.containsKey('food_id')) {
      context.handle(
        _foodIdMeta,
        foodId.isAcceptableOrUnknown(data['food_id']!, _foodIdMeta),
      );
    } else if (isInserting) {
      context.missing(_foodIdMeta);
    }
    if (data.containsKey('quantity')) {
      context.handle(
        _quantityMeta,
        quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta),
      );
    } else if (isInserting) {
      context.missing(_quantityMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PlanItemRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlanItemRow(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}synced_at'],
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      planId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plan_id'],
      )!,
      foodId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}food_id'],
      )!,
      quantity: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}quantity'],
      )!,
    );
  }

  @override
  $PlanItemsTable createAlias(String alias) {
    return $PlanItemsTable(attachedDatabase, alias);
  }
}

class PlanItemRow extends DataClass implements Insertable<PlanItemRow> {
  /// When the row was last edited on a phone. The newest edit wins.
  final DateTime updatedAt;

  /// Soft delete: the row stays so the deletion itself can sync.
  final DateTime? deletedAt;

  /// The server's stamp from the last time this row was pulled or pushed.
  final DateTime? syncedAt;

  /// Local only: true while the row has an edit the server has not seen.
  final bool dirty;
  final String id;
  final String planId;
  final String foodId;
  final double quantity;
  const PlanItemRow({
    required this.updatedAt,
    this.deletedAt,
    this.syncedAt,
    required this.dirty,
    required this.id,
    required this.planId,
    required this.foodId,
    required this.quantity,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<DateTime>(syncedAt);
    }
    map['dirty'] = Variable<bool>(dirty);
    map['id'] = Variable<String>(id);
    map['plan_id'] = Variable<String>(planId);
    map['food_id'] = Variable<String>(foodId);
    map['quantity'] = Variable<double>(quantity);
    return map;
  }

  PlanItemsCompanion toCompanion(bool nullToAbsent) {
    return PlanItemsCompanion(
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
      dirty: Value(dirty),
      id: Value(id),
      planId: Value(planId),
      foodId: Value(foodId),
      quantity: Value(quantity),
    );
  }

  factory PlanItemRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlanItemRow(
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      syncedAt: serializer.fromJson<DateTime?>(json['syncedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
      id: serializer.fromJson<String>(json['id']),
      planId: serializer.fromJson<String>(json['planId']),
      foodId: serializer.fromJson<String>(json['foodId']),
      quantity: serializer.fromJson<double>(json['quantity']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'syncedAt': serializer.toJson<DateTime?>(syncedAt),
      'dirty': serializer.toJson<bool>(dirty),
      'id': serializer.toJson<String>(id),
      'planId': serializer.toJson<String>(planId),
      'foodId': serializer.toJson<String>(foodId),
      'quantity': serializer.toJson<double>(quantity),
    };
  }

  PlanItemRow copyWith({
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<DateTime?> syncedAt = const Value.absent(),
    bool? dirty,
    String? id,
    String? planId,
    String? foodId,
    double? quantity,
  }) => PlanItemRow(
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
    dirty: dirty ?? this.dirty,
    id: id ?? this.id,
    planId: planId ?? this.planId,
    foodId: foodId ?? this.foodId,
    quantity: quantity ?? this.quantity,
  );
  PlanItemRow copyWithCompanion(PlanItemsCompanion data) {
    return PlanItemRow(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
      id: data.id.present ? data.id.value : this.id,
      planId: data.planId.present ? data.planId.value : this.planId,
      foodId: data.foodId.present ? data.foodId.value : this.foodId,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlanItemRow(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('planId: $planId, ')
          ..write('foodId: $foodId, ')
          ..write('quantity: $quantity')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    planId,
    foodId,
    quantity,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlanItemRow &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.syncedAt == this.syncedAt &&
          other.dirty == this.dirty &&
          other.id == this.id &&
          other.planId == this.planId &&
          other.foodId == this.foodId &&
          other.quantity == this.quantity);
}

class PlanItemsCompanion extends UpdateCompanion<PlanItemRow> {
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<DateTime?> syncedAt;
  final Value<bool> dirty;
  final Value<String> id;
  final Value<String> planId;
  final Value<String> foodId;
  final Value<double> quantity;
  final Value<int> rowid;
  const PlanItemsCompanion({
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.id = const Value.absent(),
    this.planId = const Value.absent(),
    this.foodId = const Value.absent(),
    this.quantity = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlanItemsCompanion.insert({
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    required String id,
    required String planId,
    required String foodId,
    required double quantity,
    this.rowid = const Value.absent(),
  }) : updatedAt = Value(updatedAt),
       id = Value(id),
       planId = Value(planId),
       foodId = Value(foodId),
       quantity = Value(quantity);
  static Insertable<PlanItemRow> custom({
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<DateTime>? syncedAt,
    Expression<bool>? dirty,
    Expression<String>? id,
    Expression<String>? planId,
    Expression<String>? foodId,
    Expression<double>? quantity,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (dirty != null) 'dirty': dirty,
      if (id != null) 'id': id,
      if (planId != null) 'plan_id': planId,
      if (foodId != null) 'food_id': foodId,
      if (quantity != null) 'quantity': quantity,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlanItemsCompanion copyWith({
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<DateTime?>? syncedAt,
    Value<bool>? dirty,
    Value<String>? id,
    Value<String>? planId,
    Value<String>? foodId,
    Value<double>? quantity,
    Value<int>? rowid,
  }) {
    return PlanItemsCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncedAt: syncedAt ?? this.syncedAt,
      dirty: dirty ?? this.dirty,
      id: id ?? this.id,
      planId: planId ?? this.planId,
      foodId: foodId ?? this.foodId,
      quantity: quantity ?? this.quantity,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (planId.present) {
      map['plan_id'] = Variable<String>(planId.value);
    }
    if (foodId.present) {
      map['food_id'] = Variable<String>(foodId.value);
    }
    if (quantity.present) {
      map['quantity'] = Variable<double>(quantity.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlanItemsCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('planId: $planId, ')
          ..write('foodId: $foodId, ')
          ..write('quantity: $quantity, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RidesTable extends Rides with TableInfo<$RidesTable, RideRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RidesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
    'synced_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _planIdMeta = const VerificationMeta('planId');
  @override
  late final GeneratedColumn<String> planId = GeneratedColumn<String>(
    'plan_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endedAtMeta = const VerificationMeta(
    'endedAt',
  );
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
    'ended_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _movingSecondsMeta = const VerificationMeta(
    'movingSeconds',
  );
  @override
  late final GeneratedColumn<int> movingSeconds = GeneratedColumn<int>(
    'moving_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _distanceKmMeta = const VerificationMeta(
    'distanceKm',
  );
  @override
  late final GeneratedColumn<double> distanceKm = GeneratedColumn<double>(
    'distance_km',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _climbMMeta = const VerificationMeta('climbM');
  @override
  late final GeneratedColumn<int> climbM = GeneratedColumn<int>(
    'climb_m',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _energyKcalLowMeta = const VerificationMeta(
    'energyKcalLow',
  );
  @override
  late final GeneratedColumn<int> energyKcalLow = GeneratedColumn<int>(
    'energy_kcal_low',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _energyKcalHighMeta = const VerificationMeta(
    'energyKcalHigh',
  );
  @override
  late final GeneratedColumn<int> energyKcalHigh = GeneratedColumn<int>(
    'energy_kcal_high',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _carbTargetGMeta = const VerificationMeta(
    'carbTargetG',
  );
  @override
  late final GeneratedColumn<int> carbTargetG = GeneratedColumn<int>(
    'carb_target_g',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _fluidTargetMlMeta = const VerificationMeta(
    'fluidTargetMl',
  );
  @override
  late final GeneratedColumn<int> fluidTargetMl = GeneratedColumn<int>(
    'fluid_target_ml',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _fuelingScoreMeta = const VerificationMeta(
    'fuelingScore',
  );
  @override
  late final GeneratedColumn<int> fuelingScore = GeneratedColumn<int>(
    'fueling_score',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _heatBandMeta = const VerificationMeta(
    'heatBand',
  );
  @override
  late final GeneratedColumn<String> heatBand = GeneratedColumn<String>(
    'heat_band',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ranOutOfEnergyMeta = const VerificationMeta(
    'ranOutOfEnergy',
  );
  @override
  late final GeneratedColumn<bool> ranOutOfEnergy = GeneratedColumn<bool>(
    'ran_out_of_energy',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("ran_out_of_energy" IN (0, 1))',
    ),
  );
  static const VerificationMeta _stomachTroubleMeta = const VerificationMeta(
    'stomachTrouble',
  );
  @override
  late final GeneratedColumn<bool> stomachTrouble = GeneratedColumn<bool>(
    'stomach_trouble',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("stomach_trouble" IN (0, 1))',
    ),
  );
  static const VerificationMeta _lessonMeta = const VerificationMeta('lesson');
  @override
  late final GeneratedColumn<String> lesson = GeneratedColumn<String>(
    'lesson',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('active'),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _setupJsonMeta = const VerificationMeta(
    'setupJson',
  );
  @override
  late final GeneratedColumn<String> setupJson = GeneratedColumn<String>(
    'setup_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _engineJsonMeta = const VerificationMeta(
    'engineJson',
  );
  @override
  late final GeneratedColumn<String> engineJson = GeneratedColumn<String>(
    'engine_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _carbsGMeta = const VerificationMeta('carbsG');
  @override
  late final GeneratedColumn<double> carbsG = GeneratedColumn<double>(
    'carbs_g',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _fluidMlMeta = const VerificationMeta(
    'fluidMl',
  );
  @override
  late final GeneratedColumn<double> fluidMl = GeneratedColumn<double>(
    'fluid_ml',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _carbGPerHMeta = const VerificationMeta(
    'carbGPerH',
  );
  @override
  late final GeneratedColumn<int> carbGPerH = GeneratedColumn<int>(
    'carb_g_per_h',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _fullyFueledMeta = const VerificationMeta(
    'fullyFueled',
  );
  @override
  late final GeneratedColumn<bool> fullyFueled = GeneratedColumn<bool>(
    'fully_fueled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("fully_fueled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    planId,
    startedAt,
    endedAt,
    movingSeconds,
    distanceKm,
    climbM,
    energyKcalLow,
    energyKcalHigh,
    carbTargetG,
    fluidTargetMl,
    fuelingScore,
    heatBand,
    ranOutOfEnergy,
    stomachTrouble,
    lesson,
    status,
    name,
    setupJson,
    engineJson,
    carbsG,
    fluidMl,
    carbGPerH,
    fullyFueled,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rides';
  @override
  VerificationContext validateIntegrity(
    Insertable<RideRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('plan_id')) {
      context.handle(
        _planIdMeta,
        planId.isAcceptableOrUnknown(data['plan_id']!, _planIdMeta),
      );
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(
        _endedAtMeta,
        endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta),
      );
    }
    if (data.containsKey('moving_seconds')) {
      context.handle(
        _movingSecondsMeta,
        movingSeconds.isAcceptableOrUnknown(
          data['moving_seconds']!,
          _movingSecondsMeta,
        ),
      );
    }
    if (data.containsKey('distance_km')) {
      context.handle(
        _distanceKmMeta,
        distanceKm.isAcceptableOrUnknown(data['distance_km']!, _distanceKmMeta),
      );
    }
    if (data.containsKey('climb_m')) {
      context.handle(
        _climbMMeta,
        climbM.isAcceptableOrUnknown(data['climb_m']!, _climbMMeta),
      );
    }
    if (data.containsKey('energy_kcal_low')) {
      context.handle(
        _energyKcalLowMeta,
        energyKcalLow.isAcceptableOrUnknown(
          data['energy_kcal_low']!,
          _energyKcalLowMeta,
        ),
      );
    }
    if (data.containsKey('energy_kcal_high')) {
      context.handle(
        _energyKcalHighMeta,
        energyKcalHigh.isAcceptableOrUnknown(
          data['energy_kcal_high']!,
          _energyKcalHighMeta,
        ),
      );
    }
    if (data.containsKey('carb_target_g')) {
      context.handle(
        _carbTargetGMeta,
        carbTargetG.isAcceptableOrUnknown(
          data['carb_target_g']!,
          _carbTargetGMeta,
        ),
      );
    }
    if (data.containsKey('fluid_target_ml')) {
      context.handle(
        _fluidTargetMlMeta,
        fluidTargetMl.isAcceptableOrUnknown(
          data['fluid_target_ml']!,
          _fluidTargetMlMeta,
        ),
      );
    }
    if (data.containsKey('fueling_score')) {
      context.handle(
        _fuelingScoreMeta,
        fuelingScore.isAcceptableOrUnknown(
          data['fueling_score']!,
          _fuelingScoreMeta,
        ),
      );
    }
    if (data.containsKey('heat_band')) {
      context.handle(
        _heatBandMeta,
        heatBand.isAcceptableOrUnknown(data['heat_band']!, _heatBandMeta),
      );
    }
    if (data.containsKey('ran_out_of_energy')) {
      context.handle(
        _ranOutOfEnergyMeta,
        ranOutOfEnergy.isAcceptableOrUnknown(
          data['ran_out_of_energy']!,
          _ranOutOfEnergyMeta,
        ),
      );
    }
    if (data.containsKey('stomach_trouble')) {
      context.handle(
        _stomachTroubleMeta,
        stomachTrouble.isAcceptableOrUnknown(
          data['stomach_trouble']!,
          _stomachTroubleMeta,
        ),
      );
    }
    if (data.containsKey('lesson')) {
      context.handle(
        _lessonMeta,
        lesson.isAcceptableOrUnknown(data['lesson']!, _lessonMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('setup_json')) {
      context.handle(
        _setupJsonMeta,
        setupJson.isAcceptableOrUnknown(data['setup_json']!, _setupJsonMeta),
      );
    }
    if (data.containsKey('engine_json')) {
      context.handle(
        _engineJsonMeta,
        engineJson.isAcceptableOrUnknown(data['engine_json']!, _engineJsonMeta),
      );
    }
    if (data.containsKey('carbs_g')) {
      context.handle(
        _carbsGMeta,
        carbsG.isAcceptableOrUnknown(data['carbs_g']!, _carbsGMeta),
      );
    }
    if (data.containsKey('fluid_ml')) {
      context.handle(
        _fluidMlMeta,
        fluidMl.isAcceptableOrUnknown(data['fluid_ml']!, _fluidMlMeta),
      );
    }
    if (data.containsKey('carb_g_per_h')) {
      context.handle(
        _carbGPerHMeta,
        carbGPerH.isAcceptableOrUnknown(data['carb_g_per_h']!, _carbGPerHMeta),
      );
    }
    if (data.containsKey('fully_fueled')) {
      context.handle(
        _fullyFueledMeta,
        fullyFueled.isAcceptableOrUnknown(
          data['fully_fueled']!,
          _fullyFueledMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RideRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RideRow(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}synced_at'],
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      planId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plan_id'],
      ),
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      endedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ended_at'],
      ),
      movingSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}moving_seconds'],
      )!,
      distanceKm: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_km'],
      )!,
      climbM: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}climb_m'],
      )!,
      energyKcalLow: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}energy_kcal_low'],
      ),
      energyKcalHigh: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}energy_kcal_high'],
      ),
      carbTargetG: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}carb_target_g'],
      )!,
      fluidTargetMl: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fluid_target_ml'],
      )!,
      fuelingScore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fueling_score'],
      ),
      heatBand: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}heat_band'],
      ),
      ranOutOfEnergy: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}ran_out_of_energy'],
      ),
      stomachTrouble: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}stomach_trouble'],
      ),
      lesson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lesson'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      setupJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}setup_json'],
      ),
      engineJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}engine_json'],
      ),
      carbsG: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}carbs_g'],
      )!,
      fluidMl: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}fluid_ml'],
      )!,
      carbGPerH: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}carb_g_per_h'],
      )!,
      fullyFueled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}fully_fueled'],
      )!,
    );
  }

  @override
  $RidesTable createAlias(String alias) {
    return $RidesTable(attachedDatabase, alias);
  }
}

class RideRow extends DataClass implements Insertable<RideRow> {
  /// When the row was last edited on a phone. The newest edit wins.
  final DateTime updatedAt;

  /// Soft delete: the row stays so the deletion itself can sync.
  final DateTime? deletedAt;

  /// The server's stamp from the last time this row was pulled or pushed.
  final DateTime? syncedAt;

  /// Local only: true while the row has an edit the server has not seen.
  final bool dirty;
  final String id;
  final String? planId;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int movingSeconds;
  final double distanceKm;
  final int climbM;
  final int? energyKcalLow;
  final int? energyKcalHigh;
  final int carbTargetG;
  final int fluidTargetMl;
  final int? fuelingScore;
  final String? heatBand;
  final bool? ranOutOfEnergy;
  final bool? stomachTrouble;
  final String? lesson;

  /// active, finished or discarded.
  final String status;

  /// What the ride was called, kept so history reads well offline.
  final String name;

  /// The engine's [RideSetup], as JSON.
  final String? setupJson;

  /// The engine's last snapshot, as JSON. This is what lets a ride carry on
  /// after the phone kills the app.
  final String? engineJson;
  final double carbsG;
  final double fluidMl;
  final int carbGPerH;
  final bool fullyFueled;
  const RideRow({
    required this.updatedAt,
    this.deletedAt,
    this.syncedAt,
    required this.dirty,
    required this.id,
    this.planId,
    required this.startedAt,
    this.endedAt,
    required this.movingSeconds,
    required this.distanceKm,
    required this.climbM,
    this.energyKcalLow,
    this.energyKcalHigh,
    required this.carbTargetG,
    required this.fluidTargetMl,
    this.fuelingScore,
    this.heatBand,
    this.ranOutOfEnergy,
    this.stomachTrouble,
    this.lesson,
    required this.status,
    required this.name,
    this.setupJson,
    this.engineJson,
    required this.carbsG,
    required this.fluidMl,
    required this.carbGPerH,
    required this.fullyFueled,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<DateTime>(syncedAt);
    }
    map['dirty'] = Variable<bool>(dirty);
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || planId != null) {
      map['plan_id'] = Variable<String>(planId);
    }
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<DateTime>(endedAt);
    }
    map['moving_seconds'] = Variable<int>(movingSeconds);
    map['distance_km'] = Variable<double>(distanceKm);
    map['climb_m'] = Variable<int>(climbM);
    if (!nullToAbsent || energyKcalLow != null) {
      map['energy_kcal_low'] = Variable<int>(energyKcalLow);
    }
    if (!nullToAbsent || energyKcalHigh != null) {
      map['energy_kcal_high'] = Variable<int>(energyKcalHigh);
    }
    map['carb_target_g'] = Variable<int>(carbTargetG);
    map['fluid_target_ml'] = Variable<int>(fluidTargetMl);
    if (!nullToAbsent || fuelingScore != null) {
      map['fueling_score'] = Variable<int>(fuelingScore);
    }
    if (!nullToAbsent || heatBand != null) {
      map['heat_band'] = Variable<String>(heatBand);
    }
    if (!nullToAbsent || ranOutOfEnergy != null) {
      map['ran_out_of_energy'] = Variable<bool>(ranOutOfEnergy);
    }
    if (!nullToAbsent || stomachTrouble != null) {
      map['stomach_trouble'] = Variable<bool>(stomachTrouble);
    }
    if (!nullToAbsent || lesson != null) {
      map['lesson'] = Variable<String>(lesson);
    }
    map['status'] = Variable<String>(status);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || setupJson != null) {
      map['setup_json'] = Variable<String>(setupJson);
    }
    if (!nullToAbsent || engineJson != null) {
      map['engine_json'] = Variable<String>(engineJson);
    }
    map['carbs_g'] = Variable<double>(carbsG);
    map['fluid_ml'] = Variable<double>(fluidMl);
    map['carb_g_per_h'] = Variable<int>(carbGPerH);
    map['fully_fueled'] = Variable<bool>(fullyFueled);
    return map;
  }

  RidesCompanion toCompanion(bool nullToAbsent) {
    return RidesCompanion(
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
      dirty: Value(dirty),
      id: Value(id),
      planId: planId == null && nullToAbsent
          ? const Value.absent()
          : Value(planId),
      startedAt: Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      movingSeconds: Value(movingSeconds),
      distanceKm: Value(distanceKm),
      climbM: Value(climbM),
      energyKcalLow: energyKcalLow == null && nullToAbsent
          ? const Value.absent()
          : Value(energyKcalLow),
      energyKcalHigh: energyKcalHigh == null && nullToAbsent
          ? const Value.absent()
          : Value(energyKcalHigh),
      carbTargetG: Value(carbTargetG),
      fluidTargetMl: Value(fluidTargetMl),
      fuelingScore: fuelingScore == null && nullToAbsent
          ? const Value.absent()
          : Value(fuelingScore),
      heatBand: heatBand == null && nullToAbsent
          ? const Value.absent()
          : Value(heatBand),
      ranOutOfEnergy: ranOutOfEnergy == null && nullToAbsent
          ? const Value.absent()
          : Value(ranOutOfEnergy),
      stomachTrouble: stomachTrouble == null && nullToAbsent
          ? const Value.absent()
          : Value(stomachTrouble),
      lesson: lesson == null && nullToAbsent
          ? const Value.absent()
          : Value(lesson),
      status: Value(status),
      name: Value(name),
      setupJson: setupJson == null && nullToAbsent
          ? const Value.absent()
          : Value(setupJson),
      engineJson: engineJson == null && nullToAbsent
          ? const Value.absent()
          : Value(engineJson),
      carbsG: Value(carbsG),
      fluidMl: Value(fluidMl),
      carbGPerH: Value(carbGPerH),
      fullyFueled: Value(fullyFueled),
    );
  }

  factory RideRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RideRow(
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      syncedAt: serializer.fromJson<DateTime?>(json['syncedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
      id: serializer.fromJson<String>(json['id']),
      planId: serializer.fromJson<String?>(json['planId']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      movingSeconds: serializer.fromJson<int>(json['movingSeconds']),
      distanceKm: serializer.fromJson<double>(json['distanceKm']),
      climbM: serializer.fromJson<int>(json['climbM']),
      energyKcalLow: serializer.fromJson<int?>(json['energyKcalLow']),
      energyKcalHigh: serializer.fromJson<int?>(json['energyKcalHigh']),
      carbTargetG: serializer.fromJson<int>(json['carbTargetG']),
      fluidTargetMl: serializer.fromJson<int>(json['fluidTargetMl']),
      fuelingScore: serializer.fromJson<int?>(json['fuelingScore']),
      heatBand: serializer.fromJson<String?>(json['heatBand']),
      ranOutOfEnergy: serializer.fromJson<bool?>(json['ranOutOfEnergy']),
      stomachTrouble: serializer.fromJson<bool?>(json['stomachTrouble']),
      lesson: serializer.fromJson<String?>(json['lesson']),
      status: serializer.fromJson<String>(json['status']),
      name: serializer.fromJson<String>(json['name']),
      setupJson: serializer.fromJson<String?>(json['setupJson']),
      engineJson: serializer.fromJson<String?>(json['engineJson']),
      carbsG: serializer.fromJson<double>(json['carbsG']),
      fluidMl: serializer.fromJson<double>(json['fluidMl']),
      carbGPerH: serializer.fromJson<int>(json['carbGPerH']),
      fullyFueled: serializer.fromJson<bool>(json['fullyFueled']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'syncedAt': serializer.toJson<DateTime?>(syncedAt),
      'dirty': serializer.toJson<bool>(dirty),
      'id': serializer.toJson<String>(id),
      'planId': serializer.toJson<String?>(planId),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'movingSeconds': serializer.toJson<int>(movingSeconds),
      'distanceKm': serializer.toJson<double>(distanceKm),
      'climbM': serializer.toJson<int>(climbM),
      'energyKcalLow': serializer.toJson<int?>(energyKcalLow),
      'energyKcalHigh': serializer.toJson<int?>(energyKcalHigh),
      'carbTargetG': serializer.toJson<int>(carbTargetG),
      'fluidTargetMl': serializer.toJson<int>(fluidTargetMl),
      'fuelingScore': serializer.toJson<int?>(fuelingScore),
      'heatBand': serializer.toJson<String?>(heatBand),
      'ranOutOfEnergy': serializer.toJson<bool?>(ranOutOfEnergy),
      'stomachTrouble': serializer.toJson<bool?>(stomachTrouble),
      'lesson': serializer.toJson<String?>(lesson),
      'status': serializer.toJson<String>(status),
      'name': serializer.toJson<String>(name),
      'setupJson': serializer.toJson<String?>(setupJson),
      'engineJson': serializer.toJson<String?>(engineJson),
      'carbsG': serializer.toJson<double>(carbsG),
      'fluidMl': serializer.toJson<double>(fluidMl),
      'carbGPerH': serializer.toJson<int>(carbGPerH),
      'fullyFueled': serializer.toJson<bool>(fullyFueled),
    };
  }

  RideRow copyWith({
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<DateTime?> syncedAt = const Value.absent(),
    bool? dirty,
    String? id,
    Value<String?> planId = const Value.absent(),
    DateTime? startedAt,
    Value<DateTime?> endedAt = const Value.absent(),
    int? movingSeconds,
    double? distanceKm,
    int? climbM,
    Value<int?> energyKcalLow = const Value.absent(),
    Value<int?> energyKcalHigh = const Value.absent(),
    int? carbTargetG,
    int? fluidTargetMl,
    Value<int?> fuelingScore = const Value.absent(),
    Value<String?> heatBand = const Value.absent(),
    Value<bool?> ranOutOfEnergy = const Value.absent(),
    Value<bool?> stomachTrouble = const Value.absent(),
    Value<String?> lesson = const Value.absent(),
    String? status,
    String? name,
    Value<String?> setupJson = const Value.absent(),
    Value<String?> engineJson = const Value.absent(),
    double? carbsG,
    double? fluidMl,
    int? carbGPerH,
    bool? fullyFueled,
  }) => RideRow(
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
    dirty: dirty ?? this.dirty,
    id: id ?? this.id,
    planId: planId.present ? planId.value : this.planId,
    startedAt: startedAt ?? this.startedAt,
    endedAt: endedAt.present ? endedAt.value : this.endedAt,
    movingSeconds: movingSeconds ?? this.movingSeconds,
    distanceKm: distanceKm ?? this.distanceKm,
    climbM: climbM ?? this.climbM,
    energyKcalLow: energyKcalLow.present
        ? energyKcalLow.value
        : this.energyKcalLow,
    energyKcalHigh: energyKcalHigh.present
        ? energyKcalHigh.value
        : this.energyKcalHigh,
    carbTargetG: carbTargetG ?? this.carbTargetG,
    fluidTargetMl: fluidTargetMl ?? this.fluidTargetMl,
    fuelingScore: fuelingScore.present ? fuelingScore.value : this.fuelingScore,
    heatBand: heatBand.present ? heatBand.value : this.heatBand,
    ranOutOfEnergy: ranOutOfEnergy.present
        ? ranOutOfEnergy.value
        : this.ranOutOfEnergy,
    stomachTrouble: stomachTrouble.present
        ? stomachTrouble.value
        : this.stomachTrouble,
    lesson: lesson.present ? lesson.value : this.lesson,
    status: status ?? this.status,
    name: name ?? this.name,
    setupJson: setupJson.present ? setupJson.value : this.setupJson,
    engineJson: engineJson.present ? engineJson.value : this.engineJson,
    carbsG: carbsG ?? this.carbsG,
    fluidMl: fluidMl ?? this.fluidMl,
    carbGPerH: carbGPerH ?? this.carbGPerH,
    fullyFueled: fullyFueled ?? this.fullyFueled,
  );
  RideRow copyWithCompanion(RidesCompanion data) {
    return RideRow(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
      id: data.id.present ? data.id.value : this.id,
      planId: data.planId.present ? data.planId.value : this.planId,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      movingSeconds: data.movingSeconds.present
          ? data.movingSeconds.value
          : this.movingSeconds,
      distanceKm: data.distanceKm.present
          ? data.distanceKm.value
          : this.distanceKm,
      climbM: data.climbM.present ? data.climbM.value : this.climbM,
      energyKcalLow: data.energyKcalLow.present
          ? data.energyKcalLow.value
          : this.energyKcalLow,
      energyKcalHigh: data.energyKcalHigh.present
          ? data.energyKcalHigh.value
          : this.energyKcalHigh,
      carbTargetG: data.carbTargetG.present
          ? data.carbTargetG.value
          : this.carbTargetG,
      fluidTargetMl: data.fluidTargetMl.present
          ? data.fluidTargetMl.value
          : this.fluidTargetMl,
      fuelingScore: data.fuelingScore.present
          ? data.fuelingScore.value
          : this.fuelingScore,
      heatBand: data.heatBand.present ? data.heatBand.value : this.heatBand,
      ranOutOfEnergy: data.ranOutOfEnergy.present
          ? data.ranOutOfEnergy.value
          : this.ranOutOfEnergy,
      stomachTrouble: data.stomachTrouble.present
          ? data.stomachTrouble.value
          : this.stomachTrouble,
      lesson: data.lesson.present ? data.lesson.value : this.lesson,
      status: data.status.present ? data.status.value : this.status,
      name: data.name.present ? data.name.value : this.name,
      setupJson: data.setupJson.present ? data.setupJson.value : this.setupJson,
      engineJson: data.engineJson.present
          ? data.engineJson.value
          : this.engineJson,
      carbsG: data.carbsG.present ? data.carbsG.value : this.carbsG,
      fluidMl: data.fluidMl.present ? data.fluidMl.value : this.fluidMl,
      carbGPerH: data.carbGPerH.present ? data.carbGPerH.value : this.carbGPerH,
      fullyFueled: data.fullyFueled.present
          ? data.fullyFueled.value
          : this.fullyFueled,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RideRow(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('planId: $planId, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('movingSeconds: $movingSeconds, ')
          ..write('distanceKm: $distanceKm, ')
          ..write('climbM: $climbM, ')
          ..write('energyKcalLow: $energyKcalLow, ')
          ..write('energyKcalHigh: $energyKcalHigh, ')
          ..write('carbTargetG: $carbTargetG, ')
          ..write('fluidTargetMl: $fluidTargetMl, ')
          ..write('fuelingScore: $fuelingScore, ')
          ..write('heatBand: $heatBand, ')
          ..write('ranOutOfEnergy: $ranOutOfEnergy, ')
          ..write('stomachTrouble: $stomachTrouble, ')
          ..write('lesson: $lesson, ')
          ..write('status: $status, ')
          ..write('name: $name, ')
          ..write('setupJson: $setupJson, ')
          ..write('engineJson: $engineJson, ')
          ..write('carbsG: $carbsG, ')
          ..write('fluidMl: $fluidMl, ')
          ..write('carbGPerH: $carbGPerH, ')
          ..write('fullyFueled: $fullyFueled')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    planId,
    startedAt,
    endedAt,
    movingSeconds,
    distanceKm,
    climbM,
    energyKcalLow,
    energyKcalHigh,
    carbTargetG,
    fluidTargetMl,
    fuelingScore,
    heatBand,
    ranOutOfEnergy,
    stomachTrouble,
    lesson,
    status,
    name,
    setupJson,
    engineJson,
    carbsG,
    fluidMl,
    carbGPerH,
    fullyFueled,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RideRow &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.syncedAt == this.syncedAt &&
          other.dirty == this.dirty &&
          other.id == this.id &&
          other.planId == this.planId &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.movingSeconds == this.movingSeconds &&
          other.distanceKm == this.distanceKm &&
          other.climbM == this.climbM &&
          other.energyKcalLow == this.energyKcalLow &&
          other.energyKcalHigh == this.energyKcalHigh &&
          other.carbTargetG == this.carbTargetG &&
          other.fluidTargetMl == this.fluidTargetMl &&
          other.fuelingScore == this.fuelingScore &&
          other.heatBand == this.heatBand &&
          other.ranOutOfEnergy == this.ranOutOfEnergy &&
          other.stomachTrouble == this.stomachTrouble &&
          other.lesson == this.lesson &&
          other.status == this.status &&
          other.name == this.name &&
          other.setupJson == this.setupJson &&
          other.engineJson == this.engineJson &&
          other.carbsG == this.carbsG &&
          other.fluidMl == this.fluidMl &&
          other.carbGPerH == this.carbGPerH &&
          other.fullyFueled == this.fullyFueled);
}

class RidesCompanion extends UpdateCompanion<RideRow> {
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<DateTime?> syncedAt;
  final Value<bool> dirty;
  final Value<String> id;
  final Value<String?> planId;
  final Value<DateTime> startedAt;
  final Value<DateTime?> endedAt;
  final Value<int> movingSeconds;
  final Value<double> distanceKm;
  final Value<int> climbM;
  final Value<int?> energyKcalLow;
  final Value<int?> energyKcalHigh;
  final Value<int> carbTargetG;
  final Value<int> fluidTargetMl;
  final Value<int?> fuelingScore;
  final Value<String?> heatBand;
  final Value<bool?> ranOutOfEnergy;
  final Value<bool?> stomachTrouble;
  final Value<String?> lesson;
  final Value<String> status;
  final Value<String> name;
  final Value<String?> setupJson;
  final Value<String?> engineJson;
  final Value<double> carbsG;
  final Value<double> fluidMl;
  final Value<int> carbGPerH;
  final Value<bool> fullyFueled;
  final Value<int> rowid;
  const RidesCompanion({
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.id = const Value.absent(),
    this.planId = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.movingSeconds = const Value.absent(),
    this.distanceKm = const Value.absent(),
    this.climbM = const Value.absent(),
    this.energyKcalLow = const Value.absent(),
    this.energyKcalHigh = const Value.absent(),
    this.carbTargetG = const Value.absent(),
    this.fluidTargetMl = const Value.absent(),
    this.fuelingScore = const Value.absent(),
    this.heatBand = const Value.absent(),
    this.ranOutOfEnergy = const Value.absent(),
    this.stomachTrouble = const Value.absent(),
    this.lesson = const Value.absent(),
    this.status = const Value.absent(),
    this.name = const Value.absent(),
    this.setupJson = const Value.absent(),
    this.engineJson = const Value.absent(),
    this.carbsG = const Value.absent(),
    this.fluidMl = const Value.absent(),
    this.carbGPerH = const Value.absent(),
    this.fullyFueled = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RidesCompanion.insert({
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    required String id,
    this.planId = const Value.absent(),
    required DateTime startedAt,
    this.endedAt = const Value.absent(),
    this.movingSeconds = const Value.absent(),
    this.distanceKm = const Value.absent(),
    this.climbM = const Value.absent(),
    this.energyKcalLow = const Value.absent(),
    this.energyKcalHigh = const Value.absent(),
    this.carbTargetG = const Value.absent(),
    this.fluidTargetMl = const Value.absent(),
    this.fuelingScore = const Value.absent(),
    this.heatBand = const Value.absent(),
    this.ranOutOfEnergy = const Value.absent(),
    this.stomachTrouble = const Value.absent(),
    this.lesson = const Value.absent(),
    this.status = const Value.absent(),
    this.name = const Value.absent(),
    this.setupJson = const Value.absent(),
    this.engineJson = const Value.absent(),
    this.carbsG = const Value.absent(),
    this.fluidMl = const Value.absent(),
    this.carbGPerH = const Value.absent(),
    this.fullyFueled = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : updatedAt = Value(updatedAt),
       id = Value(id),
       startedAt = Value(startedAt);
  static Insertable<RideRow> custom({
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<DateTime>? syncedAt,
    Expression<bool>? dirty,
    Expression<String>? id,
    Expression<String>? planId,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<int>? movingSeconds,
    Expression<double>? distanceKm,
    Expression<int>? climbM,
    Expression<int>? energyKcalLow,
    Expression<int>? energyKcalHigh,
    Expression<int>? carbTargetG,
    Expression<int>? fluidTargetMl,
    Expression<int>? fuelingScore,
    Expression<String>? heatBand,
    Expression<bool>? ranOutOfEnergy,
    Expression<bool>? stomachTrouble,
    Expression<String>? lesson,
    Expression<String>? status,
    Expression<String>? name,
    Expression<String>? setupJson,
    Expression<String>? engineJson,
    Expression<double>? carbsG,
    Expression<double>? fluidMl,
    Expression<int>? carbGPerH,
    Expression<bool>? fullyFueled,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (dirty != null) 'dirty': dirty,
      if (id != null) 'id': id,
      if (planId != null) 'plan_id': planId,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (movingSeconds != null) 'moving_seconds': movingSeconds,
      if (distanceKm != null) 'distance_km': distanceKm,
      if (climbM != null) 'climb_m': climbM,
      if (energyKcalLow != null) 'energy_kcal_low': energyKcalLow,
      if (energyKcalHigh != null) 'energy_kcal_high': energyKcalHigh,
      if (carbTargetG != null) 'carb_target_g': carbTargetG,
      if (fluidTargetMl != null) 'fluid_target_ml': fluidTargetMl,
      if (fuelingScore != null) 'fueling_score': fuelingScore,
      if (heatBand != null) 'heat_band': heatBand,
      if (ranOutOfEnergy != null) 'ran_out_of_energy': ranOutOfEnergy,
      if (stomachTrouble != null) 'stomach_trouble': stomachTrouble,
      if (lesson != null) 'lesson': lesson,
      if (status != null) 'status': status,
      if (name != null) 'name': name,
      if (setupJson != null) 'setup_json': setupJson,
      if (engineJson != null) 'engine_json': engineJson,
      if (carbsG != null) 'carbs_g': carbsG,
      if (fluidMl != null) 'fluid_ml': fluidMl,
      if (carbGPerH != null) 'carb_g_per_h': carbGPerH,
      if (fullyFueled != null) 'fully_fueled': fullyFueled,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RidesCompanion copyWith({
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<DateTime?>? syncedAt,
    Value<bool>? dirty,
    Value<String>? id,
    Value<String?>? planId,
    Value<DateTime>? startedAt,
    Value<DateTime?>? endedAt,
    Value<int>? movingSeconds,
    Value<double>? distanceKm,
    Value<int>? climbM,
    Value<int?>? energyKcalLow,
    Value<int?>? energyKcalHigh,
    Value<int>? carbTargetG,
    Value<int>? fluidTargetMl,
    Value<int?>? fuelingScore,
    Value<String?>? heatBand,
    Value<bool?>? ranOutOfEnergy,
    Value<bool?>? stomachTrouble,
    Value<String?>? lesson,
    Value<String>? status,
    Value<String>? name,
    Value<String?>? setupJson,
    Value<String?>? engineJson,
    Value<double>? carbsG,
    Value<double>? fluidMl,
    Value<int>? carbGPerH,
    Value<bool>? fullyFueled,
    Value<int>? rowid,
  }) {
    return RidesCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncedAt: syncedAt ?? this.syncedAt,
      dirty: dirty ?? this.dirty,
      id: id ?? this.id,
      planId: planId ?? this.planId,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      movingSeconds: movingSeconds ?? this.movingSeconds,
      distanceKm: distanceKm ?? this.distanceKm,
      climbM: climbM ?? this.climbM,
      energyKcalLow: energyKcalLow ?? this.energyKcalLow,
      energyKcalHigh: energyKcalHigh ?? this.energyKcalHigh,
      carbTargetG: carbTargetG ?? this.carbTargetG,
      fluidTargetMl: fluidTargetMl ?? this.fluidTargetMl,
      fuelingScore: fuelingScore ?? this.fuelingScore,
      heatBand: heatBand ?? this.heatBand,
      ranOutOfEnergy: ranOutOfEnergy ?? this.ranOutOfEnergy,
      stomachTrouble: stomachTrouble ?? this.stomachTrouble,
      lesson: lesson ?? this.lesson,
      status: status ?? this.status,
      name: name ?? this.name,
      setupJson: setupJson ?? this.setupJson,
      engineJson: engineJson ?? this.engineJson,
      carbsG: carbsG ?? this.carbsG,
      fluidMl: fluidMl ?? this.fluidMl,
      carbGPerH: carbGPerH ?? this.carbGPerH,
      fullyFueled: fullyFueled ?? this.fullyFueled,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (planId.present) {
      map['plan_id'] = Variable<String>(planId.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (movingSeconds.present) {
      map['moving_seconds'] = Variable<int>(movingSeconds.value);
    }
    if (distanceKm.present) {
      map['distance_km'] = Variable<double>(distanceKm.value);
    }
    if (climbM.present) {
      map['climb_m'] = Variable<int>(climbM.value);
    }
    if (energyKcalLow.present) {
      map['energy_kcal_low'] = Variable<int>(energyKcalLow.value);
    }
    if (energyKcalHigh.present) {
      map['energy_kcal_high'] = Variable<int>(energyKcalHigh.value);
    }
    if (carbTargetG.present) {
      map['carb_target_g'] = Variable<int>(carbTargetG.value);
    }
    if (fluidTargetMl.present) {
      map['fluid_target_ml'] = Variable<int>(fluidTargetMl.value);
    }
    if (fuelingScore.present) {
      map['fueling_score'] = Variable<int>(fuelingScore.value);
    }
    if (heatBand.present) {
      map['heat_band'] = Variable<String>(heatBand.value);
    }
    if (ranOutOfEnergy.present) {
      map['ran_out_of_energy'] = Variable<bool>(ranOutOfEnergy.value);
    }
    if (stomachTrouble.present) {
      map['stomach_trouble'] = Variable<bool>(stomachTrouble.value);
    }
    if (lesson.present) {
      map['lesson'] = Variable<String>(lesson.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (setupJson.present) {
      map['setup_json'] = Variable<String>(setupJson.value);
    }
    if (engineJson.present) {
      map['engine_json'] = Variable<String>(engineJson.value);
    }
    if (carbsG.present) {
      map['carbs_g'] = Variable<double>(carbsG.value);
    }
    if (fluidMl.present) {
      map['fluid_ml'] = Variable<double>(fluidMl.value);
    }
    if (carbGPerH.present) {
      map['carb_g_per_h'] = Variable<int>(carbGPerH.value);
    }
    if (fullyFueled.present) {
      map['fully_fueled'] = Variable<bool>(fullyFueled.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RidesCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('planId: $planId, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('movingSeconds: $movingSeconds, ')
          ..write('distanceKm: $distanceKm, ')
          ..write('climbM: $climbM, ')
          ..write('energyKcalLow: $energyKcalLow, ')
          ..write('energyKcalHigh: $energyKcalHigh, ')
          ..write('carbTargetG: $carbTargetG, ')
          ..write('fluidTargetMl: $fluidTargetMl, ')
          ..write('fuelingScore: $fuelingScore, ')
          ..write('heatBand: $heatBand, ')
          ..write('ranOutOfEnergy: $ranOutOfEnergy, ')
          ..write('stomachTrouble: $stomachTrouble, ')
          ..write('lesson: $lesson, ')
          ..write('status: $status, ')
          ..write('name: $name, ')
          ..write('setupJson: $setupJson, ')
          ..write('engineJson: $engineJson, ')
          ..write('carbsG: $carbsG, ')
          ..write('fluidMl: $fluidMl, ')
          ..write('carbGPerH: $carbGPerH, ')
          ..write('fullyFueled: $fullyFueled, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CuesTable extends Cues with TableInfo<$CuesTable, CueRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CuesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
    'synced_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rideIdMeta = const VerificationMeta('rideId');
  @override
  late final GeneratedColumn<String> rideId = GeneratedColumn<String>(
    'ride_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rideClockSMeta = const VerificationMeta(
    'rideClockS',
  );
  @override
  late final GeneratedColumn<int> rideClockS = GeneratedColumn<int>(
    'ride_clock_s',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _issuedAtMeta = const VerificationMeta(
    'issuedAt',
  );
  @override
  late final GeneratedColumn<DateTime> issuedAt = GeneratedColumn<DateTime>(
    'issued_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _priorityMeta = const VerificationMeta(
    'priority',
  );
  @override
  late final GeneratedColumn<String> priority = GeneratedColumn<String>(
    'priority',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cueTextMeta = const VerificationMeta(
    'cueText',
  );
  @override
  late final GeneratedColumn<String> cueText = GeneratedColumn<String>(
    'text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _carbsGMeta = const VerificationMeta('carbsG');
  @override
  late final GeneratedColumn<double> carbsG = GeneratedColumn<double>(
    'carbs_g',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _fluidMlMeta = const VerificationMeta(
    'fluidMl',
  );
  @override
  late final GeneratedColumn<int> fluidMl = GeneratedColumn<int>(
    'fluid_ml',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _assumedMeta = const VerificationMeta(
    'assumed',
  );
  @override
  late final GeneratedColumn<bool> assumed = GeneratedColumn<bool>(
    'assumed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("assumed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _engineIdMeta = const VerificationMeta(
    'engineId',
  );
  @override
  late final GeneratedColumn<String> engineId = GeneratedColumn<String>(
    'engine_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    rideId,
    rideClockS,
    issuedAt,
    kind,
    priority,
    cueText,
    carbsG,
    fluidMl,
    status,
    assumed,
    engineId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cues';
  @override
  VerificationContext validateIntegrity(
    Insertable<CueRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('ride_id')) {
      context.handle(
        _rideIdMeta,
        rideId.isAcceptableOrUnknown(data['ride_id']!, _rideIdMeta),
      );
    } else if (isInserting) {
      context.missing(_rideIdMeta);
    }
    if (data.containsKey('ride_clock_s')) {
      context.handle(
        _rideClockSMeta,
        rideClockS.isAcceptableOrUnknown(
          data['ride_clock_s']!,
          _rideClockSMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_rideClockSMeta);
    }
    if (data.containsKey('issued_at')) {
      context.handle(
        _issuedAtMeta,
        issuedAt.isAcceptableOrUnknown(data['issued_at']!, _issuedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_issuedAtMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('priority')) {
      context.handle(
        _priorityMeta,
        priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta),
      );
    } else if (isInserting) {
      context.missing(_priorityMeta);
    }
    if (data.containsKey('text')) {
      context.handle(
        _cueTextMeta,
        cueText.isAcceptableOrUnknown(data['text']!, _cueTextMeta),
      );
    } else if (isInserting) {
      context.missing(_cueTextMeta);
    }
    if (data.containsKey('carbs_g')) {
      context.handle(
        _carbsGMeta,
        carbsG.isAcceptableOrUnknown(data['carbs_g']!, _carbsGMeta),
      );
    }
    if (data.containsKey('fluid_ml')) {
      context.handle(
        _fluidMlMeta,
        fluidMl.isAcceptableOrUnknown(data['fluid_ml']!, _fluidMlMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('assumed')) {
      context.handle(
        _assumedMeta,
        assumed.isAcceptableOrUnknown(data['assumed']!, _assumedMeta),
      );
    }
    if (data.containsKey('engine_id')) {
      context.handle(
        _engineIdMeta,
        engineId.isAcceptableOrUnknown(data['engine_id']!, _engineIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CueRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CueRow(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}synced_at'],
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      rideId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ride_id'],
      )!,
      rideClockS: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ride_clock_s'],
      )!,
      issuedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}issued_at'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      priority: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}priority'],
      )!,
      cueText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text'],
      )!,
      carbsG: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}carbs_g'],
      )!,
      fluidMl: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fluid_ml'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      assumed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}assumed'],
      )!,
      engineId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}engine_id'],
      )!,
    );
  }

  @override
  $CuesTable createAlias(String alias) {
    return $CuesTable(attachedDatabase, alias);
  }
}

class CueRow extends DataClass implements Insertable<CueRow> {
  /// When the row was last edited on a phone. The newest edit wins.
  final DateTime updatedAt;

  /// Soft delete: the row stays so the deletion itself can sync.
  final DateTime? deletedAt;

  /// The server's stamp from the last time this row was pulled or pushed.
  final DateTime? syncedAt;

  /// Local only: true while the row has an edit the server has not seen.
  final bool dirty;
  final String id;
  final String rideId;
  final int rideClockS;
  final DateTime issuedAt;
  final String kind;
  final String priority;

  /// The cue's wording, as the rider saw it.
  final String cueText;
  final double carbsG;
  final int fluidMl;
  final String status;
  final bool assumed;

  /// Local only: the engine's own name for the cue ("c12").
  final String engineId;
  const CueRow({
    required this.updatedAt,
    this.deletedAt,
    this.syncedAt,
    required this.dirty,
    required this.id,
    required this.rideId,
    required this.rideClockS,
    required this.issuedAt,
    required this.kind,
    required this.priority,
    required this.cueText,
    required this.carbsG,
    required this.fluidMl,
    required this.status,
    required this.assumed,
    required this.engineId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<DateTime>(syncedAt);
    }
    map['dirty'] = Variable<bool>(dirty);
    map['id'] = Variable<String>(id);
    map['ride_id'] = Variable<String>(rideId);
    map['ride_clock_s'] = Variable<int>(rideClockS);
    map['issued_at'] = Variable<DateTime>(issuedAt);
    map['kind'] = Variable<String>(kind);
    map['priority'] = Variable<String>(priority);
    map['text'] = Variable<String>(cueText);
    map['carbs_g'] = Variable<double>(carbsG);
    map['fluid_ml'] = Variable<int>(fluidMl);
    map['status'] = Variable<String>(status);
    map['assumed'] = Variable<bool>(assumed);
    map['engine_id'] = Variable<String>(engineId);
    return map;
  }

  CuesCompanion toCompanion(bool nullToAbsent) {
    return CuesCompanion(
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
      dirty: Value(dirty),
      id: Value(id),
      rideId: Value(rideId),
      rideClockS: Value(rideClockS),
      issuedAt: Value(issuedAt),
      kind: Value(kind),
      priority: Value(priority),
      cueText: Value(cueText),
      carbsG: Value(carbsG),
      fluidMl: Value(fluidMl),
      status: Value(status),
      assumed: Value(assumed),
      engineId: Value(engineId),
    );
  }

  factory CueRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CueRow(
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      syncedAt: serializer.fromJson<DateTime?>(json['syncedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
      id: serializer.fromJson<String>(json['id']),
      rideId: serializer.fromJson<String>(json['rideId']),
      rideClockS: serializer.fromJson<int>(json['rideClockS']),
      issuedAt: serializer.fromJson<DateTime>(json['issuedAt']),
      kind: serializer.fromJson<String>(json['kind']),
      priority: serializer.fromJson<String>(json['priority']),
      cueText: serializer.fromJson<String>(json['cueText']),
      carbsG: serializer.fromJson<double>(json['carbsG']),
      fluidMl: serializer.fromJson<int>(json['fluidMl']),
      status: serializer.fromJson<String>(json['status']),
      assumed: serializer.fromJson<bool>(json['assumed']),
      engineId: serializer.fromJson<String>(json['engineId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'syncedAt': serializer.toJson<DateTime?>(syncedAt),
      'dirty': serializer.toJson<bool>(dirty),
      'id': serializer.toJson<String>(id),
      'rideId': serializer.toJson<String>(rideId),
      'rideClockS': serializer.toJson<int>(rideClockS),
      'issuedAt': serializer.toJson<DateTime>(issuedAt),
      'kind': serializer.toJson<String>(kind),
      'priority': serializer.toJson<String>(priority),
      'cueText': serializer.toJson<String>(cueText),
      'carbsG': serializer.toJson<double>(carbsG),
      'fluidMl': serializer.toJson<int>(fluidMl),
      'status': serializer.toJson<String>(status),
      'assumed': serializer.toJson<bool>(assumed),
      'engineId': serializer.toJson<String>(engineId),
    };
  }

  CueRow copyWith({
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<DateTime?> syncedAt = const Value.absent(),
    bool? dirty,
    String? id,
    String? rideId,
    int? rideClockS,
    DateTime? issuedAt,
    String? kind,
    String? priority,
    String? cueText,
    double? carbsG,
    int? fluidMl,
    String? status,
    bool? assumed,
    String? engineId,
  }) => CueRow(
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
    dirty: dirty ?? this.dirty,
    id: id ?? this.id,
    rideId: rideId ?? this.rideId,
    rideClockS: rideClockS ?? this.rideClockS,
    issuedAt: issuedAt ?? this.issuedAt,
    kind: kind ?? this.kind,
    priority: priority ?? this.priority,
    cueText: cueText ?? this.cueText,
    carbsG: carbsG ?? this.carbsG,
    fluidMl: fluidMl ?? this.fluidMl,
    status: status ?? this.status,
    assumed: assumed ?? this.assumed,
    engineId: engineId ?? this.engineId,
  );
  CueRow copyWithCompanion(CuesCompanion data) {
    return CueRow(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
      id: data.id.present ? data.id.value : this.id,
      rideId: data.rideId.present ? data.rideId.value : this.rideId,
      rideClockS: data.rideClockS.present
          ? data.rideClockS.value
          : this.rideClockS,
      issuedAt: data.issuedAt.present ? data.issuedAt.value : this.issuedAt,
      kind: data.kind.present ? data.kind.value : this.kind,
      priority: data.priority.present ? data.priority.value : this.priority,
      cueText: data.cueText.present ? data.cueText.value : this.cueText,
      carbsG: data.carbsG.present ? data.carbsG.value : this.carbsG,
      fluidMl: data.fluidMl.present ? data.fluidMl.value : this.fluidMl,
      status: data.status.present ? data.status.value : this.status,
      assumed: data.assumed.present ? data.assumed.value : this.assumed,
      engineId: data.engineId.present ? data.engineId.value : this.engineId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CueRow(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('rideId: $rideId, ')
          ..write('rideClockS: $rideClockS, ')
          ..write('issuedAt: $issuedAt, ')
          ..write('kind: $kind, ')
          ..write('priority: $priority, ')
          ..write('cueText: $cueText, ')
          ..write('carbsG: $carbsG, ')
          ..write('fluidMl: $fluidMl, ')
          ..write('status: $status, ')
          ..write('assumed: $assumed, ')
          ..write('engineId: $engineId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    rideId,
    rideClockS,
    issuedAt,
    kind,
    priority,
    cueText,
    carbsG,
    fluidMl,
    status,
    assumed,
    engineId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CueRow &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.syncedAt == this.syncedAt &&
          other.dirty == this.dirty &&
          other.id == this.id &&
          other.rideId == this.rideId &&
          other.rideClockS == this.rideClockS &&
          other.issuedAt == this.issuedAt &&
          other.kind == this.kind &&
          other.priority == this.priority &&
          other.cueText == this.cueText &&
          other.carbsG == this.carbsG &&
          other.fluidMl == this.fluidMl &&
          other.status == this.status &&
          other.assumed == this.assumed &&
          other.engineId == this.engineId);
}

class CuesCompanion extends UpdateCompanion<CueRow> {
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<DateTime?> syncedAt;
  final Value<bool> dirty;
  final Value<String> id;
  final Value<String> rideId;
  final Value<int> rideClockS;
  final Value<DateTime> issuedAt;
  final Value<String> kind;
  final Value<String> priority;
  final Value<String> cueText;
  final Value<double> carbsG;
  final Value<int> fluidMl;
  final Value<String> status;
  final Value<bool> assumed;
  final Value<String> engineId;
  final Value<int> rowid;
  const CuesCompanion({
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.id = const Value.absent(),
    this.rideId = const Value.absent(),
    this.rideClockS = const Value.absent(),
    this.issuedAt = const Value.absent(),
    this.kind = const Value.absent(),
    this.priority = const Value.absent(),
    this.cueText = const Value.absent(),
    this.carbsG = const Value.absent(),
    this.fluidMl = const Value.absent(),
    this.status = const Value.absent(),
    this.assumed = const Value.absent(),
    this.engineId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CuesCompanion.insert({
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    required String id,
    required String rideId,
    required int rideClockS,
    required DateTime issuedAt,
    required String kind,
    required String priority,
    required String cueText,
    this.carbsG = const Value.absent(),
    this.fluidMl = const Value.absent(),
    this.status = const Value.absent(),
    this.assumed = const Value.absent(),
    this.engineId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : updatedAt = Value(updatedAt),
       id = Value(id),
       rideId = Value(rideId),
       rideClockS = Value(rideClockS),
       issuedAt = Value(issuedAt),
       kind = Value(kind),
       priority = Value(priority),
       cueText = Value(cueText);
  static Insertable<CueRow> custom({
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<DateTime>? syncedAt,
    Expression<bool>? dirty,
    Expression<String>? id,
    Expression<String>? rideId,
    Expression<int>? rideClockS,
    Expression<DateTime>? issuedAt,
    Expression<String>? kind,
    Expression<String>? priority,
    Expression<String>? cueText,
    Expression<double>? carbsG,
    Expression<int>? fluidMl,
    Expression<String>? status,
    Expression<bool>? assumed,
    Expression<String>? engineId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (dirty != null) 'dirty': dirty,
      if (id != null) 'id': id,
      if (rideId != null) 'ride_id': rideId,
      if (rideClockS != null) 'ride_clock_s': rideClockS,
      if (issuedAt != null) 'issued_at': issuedAt,
      if (kind != null) 'kind': kind,
      if (priority != null) 'priority': priority,
      if (cueText != null) 'text': cueText,
      if (carbsG != null) 'carbs_g': carbsG,
      if (fluidMl != null) 'fluid_ml': fluidMl,
      if (status != null) 'status': status,
      if (assumed != null) 'assumed': assumed,
      if (engineId != null) 'engine_id': engineId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CuesCompanion copyWith({
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<DateTime?>? syncedAt,
    Value<bool>? dirty,
    Value<String>? id,
    Value<String>? rideId,
    Value<int>? rideClockS,
    Value<DateTime>? issuedAt,
    Value<String>? kind,
    Value<String>? priority,
    Value<String>? cueText,
    Value<double>? carbsG,
    Value<int>? fluidMl,
    Value<String>? status,
    Value<bool>? assumed,
    Value<String>? engineId,
    Value<int>? rowid,
  }) {
    return CuesCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncedAt: syncedAt ?? this.syncedAt,
      dirty: dirty ?? this.dirty,
      id: id ?? this.id,
      rideId: rideId ?? this.rideId,
      rideClockS: rideClockS ?? this.rideClockS,
      issuedAt: issuedAt ?? this.issuedAt,
      kind: kind ?? this.kind,
      priority: priority ?? this.priority,
      cueText: cueText ?? this.cueText,
      carbsG: carbsG ?? this.carbsG,
      fluidMl: fluidMl ?? this.fluidMl,
      status: status ?? this.status,
      assumed: assumed ?? this.assumed,
      engineId: engineId ?? this.engineId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (rideId.present) {
      map['ride_id'] = Variable<String>(rideId.value);
    }
    if (rideClockS.present) {
      map['ride_clock_s'] = Variable<int>(rideClockS.value);
    }
    if (issuedAt.present) {
      map['issued_at'] = Variable<DateTime>(issuedAt.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (priority.present) {
      map['priority'] = Variable<String>(priority.value);
    }
    if (cueText.present) {
      map['text'] = Variable<String>(cueText.value);
    }
    if (carbsG.present) {
      map['carbs_g'] = Variable<double>(carbsG.value);
    }
    if (fluidMl.present) {
      map['fluid_ml'] = Variable<int>(fluidMl.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (assumed.present) {
      map['assumed'] = Variable<bool>(assumed.value);
    }
    if (engineId.present) {
      map['engine_id'] = Variable<String>(engineId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CuesCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('rideId: $rideId, ')
          ..write('rideClockS: $rideClockS, ')
          ..write('issuedAt: $issuedAt, ')
          ..write('kind: $kind, ')
          ..write('priority: $priority, ')
          ..write('cueText: $cueText, ')
          ..write('carbsG: $carbsG, ')
          ..write('fluidMl: $fluidMl, ')
          ..write('status: $status, ')
          ..write('assumed: $assumed, ')
          ..write('engineId: $engineId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $IntakeLogsTable extends IntakeLogs
    with TableInfo<$IntakeLogsTable, IntakeLogRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $IntakeLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
    'synced_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rideIdMeta = const VerificationMeta('rideId');
  @override
  late final GeneratedColumn<String> rideId = GeneratedColumn<String>(
    'ride_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<DateTime> at = GeneratedColumn<DateTime>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rideClockSMeta = const VerificationMeta(
    'rideClockS',
  );
  @override
  late final GeneratedColumn<int> rideClockS = GeneratedColumn<int>(
    'ride_clock_s',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _foodIdMeta = const VerificationMeta('foodId');
  @override
  late final GeneratedColumn<String> foodId = GeneratedColumn<String>(
    'food_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _carbsGMeta = const VerificationMeta('carbsG');
  @override
  late final GeneratedColumn<double> carbsG = GeneratedColumn<double>(
    'carbs_g',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _fluidMlMeta = const VerificationMeta(
    'fluidMl',
  );
  @override
  late final GeneratedColumn<int> fluidMl = GeneratedColumn<int>(
    'fluid_ml',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sodiumMgMeta = const VerificationMeta(
    'sodiumMg',
  );
  @override
  late final GeneratedColumn<int> sodiumMg = GeneratedColumn<int>(
    'sodium_mg',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    rideId,
    at,
    rideClockS,
    foodId,
    carbsG,
    fluidMl,
    sodiumMg,
    source,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'intake_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<IntakeLogRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('ride_id')) {
      context.handle(
        _rideIdMeta,
        rideId.isAcceptableOrUnknown(data['ride_id']!, _rideIdMeta),
      );
    } else if (isInserting) {
      context.missing(_rideIdMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('ride_clock_s')) {
      context.handle(
        _rideClockSMeta,
        rideClockS.isAcceptableOrUnknown(
          data['ride_clock_s']!,
          _rideClockSMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_rideClockSMeta);
    }
    if (data.containsKey('food_id')) {
      context.handle(
        _foodIdMeta,
        foodId.isAcceptableOrUnknown(data['food_id']!, _foodIdMeta),
      );
    }
    if (data.containsKey('carbs_g')) {
      context.handle(
        _carbsGMeta,
        carbsG.isAcceptableOrUnknown(data['carbs_g']!, _carbsGMeta),
      );
    }
    if (data.containsKey('fluid_ml')) {
      context.handle(
        _fluidMlMeta,
        fluidMl.isAcceptableOrUnknown(data['fluid_ml']!, _fluidMlMeta),
      );
    }
    if (data.containsKey('sodium_mg')) {
      context.handle(
        _sodiumMgMeta,
        sodiumMg.isAcceptableOrUnknown(data['sodium_mg']!, _sodiumMgMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  IntakeLogRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return IntakeLogRow(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}synced_at'],
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      rideId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ride_id'],
      )!,
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}at'],
      )!,
      rideClockS: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ride_clock_s'],
      )!,
      foodId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}food_id'],
      ),
      carbsG: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}carbs_g'],
      )!,
      fluidMl: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fluid_ml'],
      )!,
      sodiumMg: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sodium_mg'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
    );
  }

  @override
  $IntakeLogsTable createAlias(String alias) {
    return $IntakeLogsTable(attachedDatabase, alias);
  }
}

class IntakeLogRow extends DataClass implements Insertable<IntakeLogRow> {
  /// When the row was last edited on a phone. The newest edit wins.
  final DateTime updatedAt;

  /// Soft delete: the row stays so the deletion itself can sync.
  final DateTime? deletedAt;

  /// The server's stamp from the last time this row was pulled or pushed.
  final DateTime? syncedAt;

  /// Local only: true while the row has an edit the server has not seen.
  final bool dirty;
  final String id;
  final String rideId;
  final DateTime at;
  final int rideClockS;
  final String? foodId;
  final double carbsG;
  final int fluidMl;
  final int sodiumMg;

  /// cue, manual or catch_up.
  final String source;
  const IntakeLogRow({
    required this.updatedAt,
    this.deletedAt,
    this.syncedAt,
    required this.dirty,
    required this.id,
    required this.rideId,
    required this.at,
    required this.rideClockS,
    this.foodId,
    required this.carbsG,
    required this.fluidMl,
    required this.sodiumMg,
    required this.source,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<DateTime>(syncedAt);
    }
    map['dirty'] = Variable<bool>(dirty);
    map['id'] = Variable<String>(id);
    map['ride_id'] = Variable<String>(rideId);
    map['at'] = Variable<DateTime>(at);
    map['ride_clock_s'] = Variable<int>(rideClockS);
    if (!nullToAbsent || foodId != null) {
      map['food_id'] = Variable<String>(foodId);
    }
    map['carbs_g'] = Variable<double>(carbsG);
    map['fluid_ml'] = Variable<int>(fluidMl);
    map['sodium_mg'] = Variable<int>(sodiumMg);
    map['source'] = Variable<String>(source);
    return map;
  }

  IntakeLogsCompanion toCompanion(bool nullToAbsent) {
    return IntakeLogsCompanion(
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
      dirty: Value(dirty),
      id: Value(id),
      rideId: Value(rideId),
      at: Value(at),
      rideClockS: Value(rideClockS),
      foodId: foodId == null && nullToAbsent
          ? const Value.absent()
          : Value(foodId),
      carbsG: Value(carbsG),
      fluidMl: Value(fluidMl),
      sodiumMg: Value(sodiumMg),
      source: Value(source),
    );
  }

  factory IntakeLogRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return IntakeLogRow(
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      syncedAt: serializer.fromJson<DateTime?>(json['syncedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
      id: serializer.fromJson<String>(json['id']),
      rideId: serializer.fromJson<String>(json['rideId']),
      at: serializer.fromJson<DateTime>(json['at']),
      rideClockS: serializer.fromJson<int>(json['rideClockS']),
      foodId: serializer.fromJson<String?>(json['foodId']),
      carbsG: serializer.fromJson<double>(json['carbsG']),
      fluidMl: serializer.fromJson<int>(json['fluidMl']),
      sodiumMg: serializer.fromJson<int>(json['sodiumMg']),
      source: serializer.fromJson<String>(json['source']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'syncedAt': serializer.toJson<DateTime?>(syncedAt),
      'dirty': serializer.toJson<bool>(dirty),
      'id': serializer.toJson<String>(id),
      'rideId': serializer.toJson<String>(rideId),
      'at': serializer.toJson<DateTime>(at),
      'rideClockS': serializer.toJson<int>(rideClockS),
      'foodId': serializer.toJson<String?>(foodId),
      'carbsG': serializer.toJson<double>(carbsG),
      'fluidMl': serializer.toJson<int>(fluidMl),
      'sodiumMg': serializer.toJson<int>(sodiumMg),
      'source': serializer.toJson<String>(source),
    };
  }

  IntakeLogRow copyWith({
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<DateTime?> syncedAt = const Value.absent(),
    bool? dirty,
    String? id,
    String? rideId,
    DateTime? at,
    int? rideClockS,
    Value<String?> foodId = const Value.absent(),
    double? carbsG,
    int? fluidMl,
    int? sodiumMg,
    String? source,
  }) => IntakeLogRow(
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
    dirty: dirty ?? this.dirty,
    id: id ?? this.id,
    rideId: rideId ?? this.rideId,
    at: at ?? this.at,
    rideClockS: rideClockS ?? this.rideClockS,
    foodId: foodId.present ? foodId.value : this.foodId,
    carbsG: carbsG ?? this.carbsG,
    fluidMl: fluidMl ?? this.fluidMl,
    sodiumMg: sodiumMg ?? this.sodiumMg,
    source: source ?? this.source,
  );
  IntakeLogRow copyWithCompanion(IntakeLogsCompanion data) {
    return IntakeLogRow(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
      id: data.id.present ? data.id.value : this.id,
      rideId: data.rideId.present ? data.rideId.value : this.rideId,
      at: data.at.present ? data.at.value : this.at,
      rideClockS: data.rideClockS.present
          ? data.rideClockS.value
          : this.rideClockS,
      foodId: data.foodId.present ? data.foodId.value : this.foodId,
      carbsG: data.carbsG.present ? data.carbsG.value : this.carbsG,
      fluidMl: data.fluidMl.present ? data.fluidMl.value : this.fluidMl,
      sodiumMg: data.sodiumMg.present ? data.sodiumMg.value : this.sodiumMg,
      source: data.source.present ? data.source.value : this.source,
    );
  }

  @override
  String toString() {
    return (StringBuffer('IntakeLogRow(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('rideId: $rideId, ')
          ..write('at: $at, ')
          ..write('rideClockS: $rideClockS, ')
          ..write('foodId: $foodId, ')
          ..write('carbsG: $carbsG, ')
          ..write('fluidMl: $fluidMl, ')
          ..write('sodiumMg: $sodiumMg, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    id,
    rideId,
    at,
    rideClockS,
    foodId,
    carbsG,
    fluidMl,
    sodiumMg,
    source,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is IntakeLogRow &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.syncedAt == this.syncedAt &&
          other.dirty == this.dirty &&
          other.id == this.id &&
          other.rideId == this.rideId &&
          other.at == this.at &&
          other.rideClockS == this.rideClockS &&
          other.foodId == this.foodId &&
          other.carbsG == this.carbsG &&
          other.fluidMl == this.fluidMl &&
          other.sodiumMg == this.sodiumMg &&
          other.source == this.source);
}

class IntakeLogsCompanion extends UpdateCompanion<IntakeLogRow> {
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<DateTime?> syncedAt;
  final Value<bool> dirty;
  final Value<String> id;
  final Value<String> rideId;
  final Value<DateTime> at;
  final Value<int> rideClockS;
  final Value<String?> foodId;
  final Value<double> carbsG;
  final Value<int> fluidMl;
  final Value<int> sodiumMg;
  final Value<String> source;
  final Value<int> rowid;
  const IntakeLogsCompanion({
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.id = const Value.absent(),
    this.rideId = const Value.absent(),
    this.at = const Value.absent(),
    this.rideClockS = const Value.absent(),
    this.foodId = const Value.absent(),
    this.carbsG = const Value.absent(),
    this.fluidMl = const Value.absent(),
    this.sodiumMg = const Value.absent(),
    this.source = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  IntakeLogsCompanion.insert({
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    required String id,
    required String rideId,
    required DateTime at,
    required int rideClockS,
    this.foodId = const Value.absent(),
    this.carbsG = const Value.absent(),
    this.fluidMl = const Value.absent(),
    this.sodiumMg = const Value.absent(),
    required String source,
    this.rowid = const Value.absent(),
  }) : updatedAt = Value(updatedAt),
       id = Value(id),
       rideId = Value(rideId),
       at = Value(at),
       rideClockS = Value(rideClockS),
       source = Value(source);
  static Insertable<IntakeLogRow> custom({
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<DateTime>? syncedAt,
    Expression<bool>? dirty,
    Expression<String>? id,
    Expression<String>? rideId,
    Expression<DateTime>? at,
    Expression<int>? rideClockS,
    Expression<String>? foodId,
    Expression<double>? carbsG,
    Expression<int>? fluidMl,
    Expression<int>? sodiumMg,
    Expression<String>? source,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (dirty != null) 'dirty': dirty,
      if (id != null) 'id': id,
      if (rideId != null) 'ride_id': rideId,
      if (at != null) 'at': at,
      if (rideClockS != null) 'ride_clock_s': rideClockS,
      if (foodId != null) 'food_id': foodId,
      if (carbsG != null) 'carbs_g': carbsG,
      if (fluidMl != null) 'fluid_ml': fluidMl,
      if (sodiumMg != null) 'sodium_mg': sodiumMg,
      if (source != null) 'source': source,
      if (rowid != null) 'rowid': rowid,
    });
  }

  IntakeLogsCompanion copyWith({
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<DateTime?>? syncedAt,
    Value<bool>? dirty,
    Value<String>? id,
    Value<String>? rideId,
    Value<DateTime>? at,
    Value<int>? rideClockS,
    Value<String?>? foodId,
    Value<double>? carbsG,
    Value<int>? fluidMl,
    Value<int>? sodiumMg,
    Value<String>? source,
    Value<int>? rowid,
  }) {
    return IntakeLogsCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncedAt: syncedAt ?? this.syncedAt,
      dirty: dirty ?? this.dirty,
      id: id ?? this.id,
      rideId: rideId ?? this.rideId,
      at: at ?? this.at,
      rideClockS: rideClockS ?? this.rideClockS,
      foodId: foodId ?? this.foodId,
      carbsG: carbsG ?? this.carbsG,
      fluidMl: fluidMl ?? this.fluidMl,
      sodiumMg: sodiumMg ?? this.sodiumMg,
      source: source ?? this.source,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (rideId.present) {
      map['ride_id'] = Variable<String>(rideId.value);
    }
    if (at.present) {
      map['at'] = Variable<DateTime>(at.value);
    }
    if (rideClockS.present) {
      map['ride_clock_s'] = Variable<int>(rideClockS.value);
    }
    if (foodId.present) {
      map['food_id'] = Variable<String>(foodId.value);
    }
    if (carbsG.present) {
      map['carbs_g'] = Variable<double>(carbsG.value);
    }
    if (fluidMl.present) {
      map['fluid_ml'] = Variable<int>(fluidMl.value);
    }
    if (sodiumMg.present) {
      map['sodium_mg'] = Variable<int>(sodiumMg.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('IntakeLogsCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('id: $id, ')
          ..write('rideId: $rideId, ')
          ..write('at: $at, ')
          ..write('rideClockS: $rideClockS, ')
          ..write('foodId: $foodId, ')
          ..write('carbsG: $carbsG, ')
          ..write('fluidMl: $fluidMl, ')
          ..write('sodiumMg: $sodiumMg, ')
          ..write('source: $source, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WeightLogsTable extends WeightLogs
    with TableInfo<$WeightLogsTable, WeightLogRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WeightLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
    'synced_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _loggedOnMeta = const VerificationMeta(
    'loggedOn',
  );
  @override
  late final GeneratedColumn<String> loggedOn = GeneratedColumn<String>(
    'logged_on',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weightKgMeta = const VerificationMeta(
    'weightKg',
  );
  @override
  late final GeneratedColumn<double> weightKg = GeneratedColumn<double>(
    'weight_kg',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    deletedAt,
    syncedAt,
    dirty,
    loggedOn,
    weightKg,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'weight_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<WeightLogRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    if (data.containsKey('logged_on')) {
      context.handle(
        _loggedOnMeta,
        loggedOn.isAcceptableOrUnknown(data['logged_on']!, _loggedOnMeta),
      );
    } else if (isInserting) {
      context.missing(_loggedOnMeta);
    }
    if (data.containsKey('weight_kg')) {
      context.handle(
        _weightKgMeta,
        weightKg.isAcceptableOrUnknown(data['weight_kg']!, _weightKgMeta),
      );
    } else if (isInserting) {
      context.missing(_weightKgMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {loggedOn};
  @override
  WeightLogRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WeightLogRow(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}synced_at'],
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
      loggedOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}logged_on'],
      )!,
      weightKg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}weight_kg'],
      )!,
    );
  }

  @override
  $WeightLogsTable createAlias(String alias) {
    return $WeightLogsTable(attachedDatabase, alias);
  }
}

class WeightLogRow extends DataClass implements Insertable<WeightLogRow> {
  /// When the row was last edited on a phone. The newest edit wins.
  final DateTime updatedAt;

  /// Soft delete: the row stays so the deletion itself can sync.
  final DateTime? deletedAt;

  /// The server's stamp from the last time this row was pulled or pushed.
  final DateTime? syncedAt;

  /// Local only: true while the row has an edit the server has not seen.
  final bool dirty;
  final String loggedOn;
  final double weightKg;
  const WeightLogRow({
    required this.updatedAt,
    this.deletedAt,
    this.syncedAt,
    required this.dirty,
    required this.loggedOn,
    required this.weightKg,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<DateTime>(syncedAt);
    }
    map['dirty'] = Variable<bool>(dirty);
    map['logged_on'] = Variable<String>(loggedOn);
    map['weight_kg'] = Variable<double>(weightKg);
    return map;
  }

  WeightLogsCompanion toCompanion(bool nullToAbsent) {
    return WeightLogsCompanion(
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
      dirty: Value(dirty),
      loggedOn: Value(loggedOn),
      weightKg: Value(weightKg),
    );
  }

  factory WeightLogRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WeightLogRow(
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      syncedAt: serializer.fromJson<DateTime?>(json['syncedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
      loggedOn: serializer.fromJson<String>(json['loggedOn']),
      weightKg: serializer.fromJson<double>(json['weightKg']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'syncedAt': serializer.toJson<DateTime?>(syncedAt),
      'dirty': serializer.toJson<bool>(dirty),
      'loggedOn': serializer.toJson<String>(loggedOn),
      'weightKg': serializer.toJson<double>(weightKg),
    };
  }

  WeightLogRow copyWith({
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<DateTime?> syncedAt = const Value.absent(),
    bool? dirty,
    String? loggedOn,
    double? weightKg,
  }) => WeightLogRow(
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
    dirty: dirty ?? this.dirty,
    loggedOn: loggedOn ?? this.loggedOn,
    weightKg: weightKg ?? this.weightKg,
  );
  WeightLogRow copyWithCompanion(WeightLogsCompanion data) {
    return WeightLogRow(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
      loggedOn: data.loggedOn.present ? data.loggedOn.value : this.loggedOn,
      weightKg: data.weightKg.present ? data.weightKg.value : this.weightKg,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WeightLogRow(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('loggedOn: $loggedOn, ')
          ..write('weightKg: $weightKg')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(updatedAt, deletedAt, syncedAt, dirty, loggedOn, weightKg);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WeightLogRow &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.syncedAt == this.syncedAt &&
          other.dirty == this.dirty &&
          other.loggedOn == this.loggedOn &&
          other.weightKg == this.weightKg);
}

class WeightLogsCompanion extends UpdateCompanion<WeightLogRow> {
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<DateTime?> syncedAt;
  final Value<bool> dirty;
  final Value<String> loggedOn;
  final Value<double> weightKg;
  final Value<int> rowid;
  const WeightLogsCompanion({
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.loggedOn = const Value.absent(),
    this.weightKg = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WeightLogsCompanion.insert({
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    required String loggedOn,
    required double weightKg,
    this.rowid = const Value.absent(),
  }) : updatedAt = Value(updatedAt),
       loggedOn = Value(loggedOn),
       weightKg = Value(weightKg);
  static Insertable<WeightLogRow> custom({
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<DateTime>? syncedAt,
    Expression<bool>? dirty,
    Expression<String>? loggedOn,
    Expression<double>? weightKg,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (dirty != null) 'dirty': dirty,
      if (loggedOn != null) 'logged_on': loggedOn,
      if (weightKg != null) 'weight_kg': weightKg,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WeightLogsCompanion copyWith({
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<DateTime?>? syncedAt,
    Value<bool>? dirty,
    Value<String>? loggedOn,
    Value<double>? weightKg,
    Value<int>? rowid,
  }) {
    return WeightLogsCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncedAt: syncedAt ?? this.syncedAt,
      dirty: dirty ?? this.dirty,
      loggedOn: loggedOn ?? this.loggedOn,
      weightKg: weightKg ?? this.weightKg,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (loggedOn.present) {
      map['logged_on'] = Variable<String>(loggedOn.value);
    }
    if (weightKg.present) {
      map['weight_kg'] = Variable<double>(weightKg.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WeightLogsCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('dirty: $dirty, ')
          ..write('loggedOn: $loggedOn, ')
          ..write('weightKg: $weightKg, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RideSamplesTable extends RideSamples
    with TableInfo<$RideSamplesTable, RideSampleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RideSamplesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _rideIdMeta = const VerificationMeta('rideId');
  @override
  late final GeneratedColumn<String> rideId = GeneratedColumn<String>(
    'ride_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tSMeta = const VerificationMeta('tS');
  @override
  late final GeneratedColumn<int> tS = GeneratedColumn<int>(
    't_s',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _latMeta = const VerificationMeta('lat');
  @override
  late final GeneratedColumn<double> lat = GeneratedColumn<double>(
    'lat',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lonMeta = const VerificationMeta('lon');
  @override
  late final GeneratedColumn<double> lon = GeneratedColumn<double>(
    'lon',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _altitudeMMeta = const VerificationMeta(
    'altitudeM',
  );
  @override
  late final GeneratedColumn<double> altitudeM = GeneratedColumn<double>(
    'altitude_m',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _speedMpsMeta = const VerificationMeta(
    'speedMps',
  );
  @override
  late final GeneratedColumn<double> speedMps = GeneratedColumn<double>(
    'speed_mps',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _heartRateMeta = const VerificationMeta(
    'heartRate',
  );
  @override
  late final GeneratedColumn<int> heartRate = GeneratedColumn<int>(
    'heart_rate',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _uploadedMeta = const VerificationMeta(
    'uploaded',
  );
  @override
  late final GeneratedColumn<bool> uploaded = GeneratedColumn<bool>(
    'uploaded',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("uploaded" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    rideId,
    tS,
    lat,
    lon,
    altitudeM,
    speedMps,
    heartRate,
    uploaded,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ride_samples';
  @override
  VerificationContext validateIntegrity(
    Insertable<RideSampleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('ride_id')) {
      context.handle(
        _rideIdMeta,
        rideId.isAcceptableOrUnknown(data['ride_id']!, _rideIdMeta),
      );
    } else if (isInserting) {
      context.missing(_rideIdMeta);
    }
    if (data.containsKey('t_s')) {
      context.handle(_tSMeta, tS.isAcceptableOrUnknown(data['t_s']!, _tSMeta));
    } else if (isInserting) {
      context.missing(_tSMeta);
    }
    if (data.containsKey('lat')) {
      context.handle(
        _latMeta,
        lat.isAcceptableOrUnknown(data['lat']!, _latMeta),
      );
    } else if (isInserting) {
      context.missing(_latMeta);
    }
    if (data.containsKey('lon')) {
      context.handle(
        _lonMeta,
        lon.isAcceptableOrUnknown(data['lon']!, _lonMeta),
      );
    } else if (isInserting) {
      context.missing(_lonMeta);
    }
    if (data.containsKey('altitude_m')) {
      context.handle(
        _altitudeMMeta,
        altitudeM.isAcceptableOrUnknown(data['altitude_m']!, _altitudeMMeta),
      );
    }
    if (data.containsKey('speed_mps')) {
      context.handle(
        _speedMpsMeta,
        speedMps.isAcceptableOrUnknown(data['speed_mps']!, _speedMpsMeta),
      );
    }
    if (data.containsKey('heart_rate')) {
      context.handle(
        _heartRateMeta,
        heartRate.isAcceptableOrUnknown(data['heart_rate']!, _heartRateMeta),
      );
    }
    if (data.containsKey('uploaded')) {
      context.handle(
        _uploadedMeta,
        uploaded.isAcceptableOrUnknown(data['uploaded']!, _uploadedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {rideId, tS};
  @override
  RideSampleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RideSampleRow(
      rideId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ride_id'],
      )!,
      tS: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}t_s'],
      )!,
      lat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lat'],
      )!,
      lon: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lon'],
      )!,
      altitudeM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}altitude_m'],
      ),
      speedMps: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}speed_mps'],
      ),
      heartRate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}heart_rate'],
      ),
      uploaded: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}uploaded'],
      )!,
    );
  }

  @override
  $RideSamplesTable createAlias(String alias) {
    return $RideSamplesTable(attachedDatabase, alias);
  }
}

class RideSampleRow extends DataClass implements Insertable<RideSampleRow> {
  final String rideId;
  final int tS;
  final double lat;
  final double lon;
  final double? altitudeM;
  final double? speedMps;
  final int? heartRate;
  final bool uploaded;
  const RideSampleRow({
    required this.rideId,
    required this.tS,
    required this.lat,
    required this.lon,
    this.altitudeM,
    this.speedMps,
    this.heartRate,
    required this.uploaded,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['ride_id'] = Variable<String>(rideId);
    map['t_s'] = Variable<int>(tS);
    map['lat'] = Variable<double>(lat);
    map['lon'] = Variable<double>(lon);
    if (!nullToAbsent || altitudeM != null) {
      map['altitude_m'] = Variable<double>(altitudeM);
    }
    if (!nullToAbsent || speedMps != null) {
      map['speed_mps'] = Variable<double>(speedMps);
    }
    if (!nullToAbsent || heartRate != null) {
      map['heart_rate'] = Variable<int>(heartRate);
    }
    map['uploaded'] = Variable<bool>(uploaded);
    return map;
  }

  RideSamplesCompanion toCompanion(bool nullToAbsent) {
    return RideSamplesCompanion(
      rideId: Value(rideId),
      tS: Value(tS),
      lat: Value(lat),
      lon: Value(lon),
      altitudeM: altitudeM == null && nullToAbsent
          ? const Value.absent()
          : Value(altitudeM),
      speedMps: speedMps == null && nullToAbsent
          ? const Value.absent()
          : Value(speedMps),
      heartRate: heartRate == null && nullToAbsent
          ? const Value.absent()
          : Value(heartRate),
      uploaded: Value(uploaded),
    );
  }

  factory RideSampleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RideSampleRow(
      rideId: serializer.fromJson<String>(json['rideId']),
      tS: serializer.fromJson<int>(json['tS']),
      lat: serializer.fromJson<double>(json['lat']),
      lon: serializer.fromJson<double>(json['lon']),
      altitudeM: serializer.fromJson<double?>(json['altitudeM']),
      speedMps: serializer.fromJson<double?>(json['speedMps']),
      heartRate: serializer.fromJson<int?>(json['heartRate']),
      uploaded: serializer.fromJson<bool>(json['uploaded']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'rideId': serializer.toJson<String>(rideId),
      'tS': serializer.toJson<int>(tS),
      'lat': serializer.toJson<double>(lat),
      'lon': serializer.toJson<double>(lon),
      'altitudeM': serializer.toJson<double?>(altitudeM),
      'speedMps': serializer.toJson<double?>(speedMps),
      'heartRate': serializer.toJson<int?>(heartRate),
      'uploaded': serializer.toJson<bool>(uploaded),
    };
  }

  RideSampleRow copyWith({
    String? rideId,
    int? tS,
    double? lat,
    double? lon,
    Value<double?> altitudeM = const Value.absent(),
    Value<double?> speedMps = const Value.absent(),
    Value<int?> heartRate = const Value.absent(),
    bool? uploaded,
  }) => RideSampleRow(
    rideId: rideId ?? this.rideId,
    tS: tS ?? this.tS,
    lat: lat ?? this.lat,
    lon: lon ?? this.lon,
    altitudeM: altitudeM.present ? altitudeM.value : this.altitudeM,
    speedMps: speedMps.present ? speedMps.value : this.speedMps,
    heartRate: heartRate.present ? heartRate.value : this.heartRate,
    uploaded: uploaded ?? this.uploaded,
  );
  RideSampleRow copyWithCompanion(RideSamplesCompanion data) {
    return RideSampleRow(
      rideId: data.rideId.present ? data.rideId.value : this.rideId,
      tS: data.tS.present ? data.tS.value : this.tS,
      lat: data.lat.present ? data.lat.value : this.lat,
      lon: data.lon.present ? data.lon.value : this.lon,
      altitudeM: data.altitudeM.present ? data.altitudeM.value : this.altitudeM,
      speedMps: data.speedMps.present ? data.speedMps.value : this.speedMps,
      heartRate: data.heartRate.present ? data.heartRate.value : this.heartRate,
      uploaded: data.uploaded.present ? data.uploaded.value : this.uploaded,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RideSampleRow(')
          ..write('rideId: $rideId, ')
          ..write('tS: $tS, ')
          ..write('lat: $lat, ')
          ..write('lon: $lon, ')
          ..write('altitudeM: $altitudeM, ')
          ..write('speedMps: $speedMps, ')
          ..write('heartRate: $heartRate, ')
          ..write('uploaded: $uploaded')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    rideId,
    tS,
    lat,
    lon,
    altitudeM,
    speedMps,
    heartRate,
    uploaded,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RideSampleRow &&
          other.rideId == this.rideId &&
          other.tS == this.tS &&
          other.lat == this.lat &&
          other.lon == this.lon &&
          other.altitudeM == this.altitudeM &&
          other.speedMps == this.speedMps &&
          other.heartRate == this.heartRate &&
          other.uploaded == this.uploaded);
}

class RideSamplesCompanion extends UpdateCompanion<RideSampleRow> {
  final Value<String> rideId;
  final Value<int> tS;
  final Value<double> lat;
  final Value<double> lon;
  final Value<double?> altitudeM;
  final Value<double?> speedMps;
  final Value<int?> heartRate;
  final Value<bool> uploaded;
  final Value<int> rowid;
  const RideSamplesCompanion({
    this.rideId = const Value.absent(),
    this.tS = const Value.absent(),
    this.lat = const Value.absent(),
    this.lon = const Value.absent(),
    this.altitudeM = const Value.absent(),
    this.speedMps = const Value.absent(),
    this.heartRate = const Value.absent(),
    this.uploaded = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RideSamplesCompanion.insert({
    required String rideId,
    required int tS,
    required double lat,
    required double lon,
    this.altitudeM = const Value.absent(),
    this.speedMps = const Value.absent(),
    this.heartRate = const Value.absent(),
    this.uploaded = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : rideId = Value(rideId),
       tS = Value(tS),
       lat = Value(lat),
       lon = Value(lon);
  static Insertable<RideSampleRow> custom({
    Expression<String>? rideId,
    Expression<int>? tS,
    Expression<double>? lat,
    Expression<double>? lon,
    Expression<double>? altitudeM,
    Expression<double>? speedMps,
    Expression<int>? heartRate,
    Expression<bool>? uploaded,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (rideId != null) 'ride_id': rideId,
      if (tS != null) 't_s': tS,
      if (lat != null) 'lat': lat,
      if (lon != null) 'lon': lon,
      if (altitudeM != null) 'altitude_m': altitudeM,
      if (speedMps != null) 'speed_mps': speedMps,
      if (heartRate != null) 'heart_rate': heartRate,
      if (uploaded != null) 'uploaded': uploaded,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RideSamplesCompanion copyWith({
    Value<String>? rideId,
    Value<int>? tS,
    Value<double>? lat,
    Value<double>? lon,
    Value<double?>? altitudeM,
    Value<double?>? speedMps,
    Value<int?>? heartRate,
    Value<bool>? uploaded,
    Value<int>? rowid,
  }) {
    return RideSamplesCompanion(
      rideId: rideId ?? this.rideId,
      tS: tS ?? this.tS,
      lat: lat ?? this.lat,
      lon: lon ?? this.lon,
      altitudeM: altitudeM ?? this.altitudeM,
      speedMps: speedMps ?? this.speedMps,
      heartRate: heartRate ?? this.heartRate,
      uploaded: uploaded ?? this.uploaded,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (rideId.present) {
      map['ride_id'] = Variable<String>(rideId.value);
    }
    if (tS.present) {
      map['t_s'] = Variable<int>(tS.value);
    }
    if (lat.present) {
      map['lat'] = Variable<double>(lat.value);
    }
    if (lon.present) {
      map['lon'] = Variable<double>(lon.value);
    }
    if (altitudeM.present) {
      map['altitude_m'] = Variable<double>(altitudeM.value);
    }
    if (speedMps.present) {
      map['speed_mps'] = Variable<double>(speedMps.value);
    }
    if (heartRate.present) {
      map['heart_rate'] = Variable<int>(heartRate.value);
    }
    if (uploaded.present) {
      map['uploaded'] = Variable<bool>(uploaded.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RideSamplesCompanion(')
          ..write('rideId: $rideId, ')
          ..write('tS: $tS, ')
          ..write('lat: $lat, ')
          ..write('lon: $lon, ')
          ..write('altitudeM: $altitudeM, ')
          ..write('speedMps: $speedMps, ')
          ..write('heartRate: $heartRate, ')
          ..write('uploaded: $uploaded, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SettingsTable extends Settings
    with TableInfo<$SettingsTable, SettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<SettingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettingRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $SettingsTable createAlias(String alias) {
    return $SettingsTable(attachedDatabase, alias);
  }
}

class SettingRow extends DataClass implements Insertable<SettingRow> {
  final String key;
  final String value;
  const SettingRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SettingsCompanion toCompanion(bool nullToAbsent) {
    return SettingsCompanion(key: Value(key), value: Value(value));
  }

  factory SettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettingRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  SettingRow copyWith({String? key, String? value}) =>
      SettingRow(key: key ?? this.key, value: value ?? this.value);
  SettingRow copyWithCompanion(SettingsCompanion data) {
    return SettingRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettingRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SettingRow &&
          other.key == this.key &&
          other.value == this.value);
}

class SettingsCompanion extends UpdateCompanion<SettingRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<SettingRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return SettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ProfilesTable profiles = $ProfilesTable(this);
  late final $SweatTestsTable sweatTests = $SweatTestsTable(this);
  late final $FoodsTable foods = $FoodsTable(this);
  late final $RidePlansTable ridePlans = $RidePlansTable(this);
  late final $PlanItemsTable planItems = $PlanItemsTable(this);
  late final $RidesTable rides = $RidesTable(this);
  late final $CuesTable cues = $CuesTable(this);
  late final $IntakeLogsTable intakeLogs = $IntakeLogsTable(this);
  late final $WeightLogsTable weightLogs = $WeightLogsTable(this);
  late final $RideSamplesTable rideSamples = $RideSamplesTable(this);
  late final $SettingsTable settings = $SettingsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    profiles,
    sweatTests,
    foods,
    ridePlans,
    planItems,
    rides,
    cues,
    intakeLogs,
    weightLogs,
    rideSamples,
    settings,
  ];
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);
}

typedef $$ProfilesTableCreateCompanionBuilder = ProfilesCompanion Function({
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  Value<String> id,
  required double weightKg,
  required int birthYear,
  Value<String> experienceLevel,
  Value<int?> maxHeartRate,
  Value<String> units,
  Value<String> language,
  Value<bool> highCarbEnabled,
  Value<String> cueConfirmation,
  Value<bool> routeBackup,
  Value<int?> consentVersion,
  Value<DateTime?> consentedAt,
  Value<int> rowid,
});
typedef $$ProfilesTableUpdateCompanionBuilder = ProfilesCompanion Function({
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  Value<String> id,
  Value<double> weightKg,
  Value<int> birthYear,
  Value<String> experienceLevel,
  Value<int?> maxHeartRate,
  Value<String> units,
  Value<String> language,
  Value<bool> highCarbEnabled,
  Value<String> cueConfirmation,
  Value<bool> routeBackup,
  Value<int?> consentVersion,
  Value<DateTime?> consentedAt,
  Value<int> rowid,
});

class $$ProfilesTableFilterComposer
    extends Composer<_$AppDatabase, $ProfilesTable> {
  $$ProfilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get birthYear => $composableBuilder(
    column: $table.birthYear,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get experienceLevel => $composableBuilder(
    column: $table.experienceLevel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxHeartRate => $composableBuilder(
    column: $table.maxHeartRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get units => $composableBuilder(
    column: $table.units,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get language => $composableBuilder(
    column: $table.language,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get highCarbEnabled => $composableBuilder(
    column: $table.highCarbEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cueConfirmation => $composableBuilder(
    column: $table.cueConfirmation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get routeBackup => $composableBuilder(
    column: $table.routeBackup,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get consentVersion => $composableBuilder(
    column: $table.consentVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get consentedAt => $composableBuilder(
    column: $table.consentedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProfilesTableOrderingComposer
    extends Composer<_$AppDatabase, $ProfilesTable> {
  $$ProfilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get birthYear => $composableBuilder(
    column: $table.birthYear,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get experienceLevel => $composableBuilder(
    column: $table.experienceLevel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxHeartRate => $composableBuilder(
    column: $table.maxHeartRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get units => $composableBuilder(
    column: $table.units,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get language => $composableBuilder(
    column: $table.language,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get highCarbEnabled => $composableBuilder(
    column: $table.highCarbEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cueConfirmation => $composableBuilder(
    column: $table.cueConfirmation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get routeBackup => $composableBuilder(
    column: $table.routeBackup,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get consentVersion => $composableBuilder(
    column: $table.consentVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get consentedAt => $composableBuilder(
    column: $table.consentedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProfilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProfilesTable> {
  $$ProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<double> get weightKg =>
      $composableBuilder(column: $table.weightKg, builder: (column) => column);

  GeneratedColumn<int> get birthYear =>
      $composableBuilder(column: $table.birthYear, builder: (column) => column);

  GeneratedColumn<String> get experienceLevel => $composableBuilder(
    column: $table.experienceLevel,
    builder: (column) => column,
  );

  GeneratedColumn<int> get maxHeartRate => $composableBuilder(
    column: $table.maxHeartRate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get units =>
      $composableBuilder(column: $table.units, builder: (column) => column);

  GeneratedColumn<String> get language =>
      $composableBuilder(column: $table.language, builder: (column) => column);

  GeneratedColumn<bool> get highCarbEnabled => $composableBuilder(
    column: $table.highCarbEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cueConfirmation => $composableBuilder(
    column: $table.cueConfirmation,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get routeBackup => $composableBuilder(
    column: $table.routeBackup,
    builder: (column) => column,
  );

  GeneratedColumn<int> get consentVersion => $composableBuilder(
    column: $table.consentVersion,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get consentedAt => $composableBuilder(
    column: $table.consentedAt,
    builder: (column) => column,
  );
}

class $$ProfilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProfilesTable,
          ProfileRow,
          $$ProfilesTableFilterComposer,
          $$ProfilesTableOrderingComposer,
          $$ProfilesTableAnnotationComposer,
          $$ProfilesTableCreateCompanionBuilder,
          $$ProfilesTableUpdateCompanionBuilder,
          (
            ProfileRow,
            BaseReferences<_$AppDatabase, $ProfilesTable, ProfileRow>,
          ),
          ProfileRow,
          PrefetchHooks Function()
        > {
  $$ProfilesTableTableManager(_$AppDatabase db, $ProfilesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProfilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<double> weightKg = const Value.absent(),
                Value<int> birthYear = const Value.absent(),
                Value<String> experienceLevel = const Value.absent(),
                Value<int?> maxHeartRate = const Value.absent(),
                Value<String> units = const Value.absent(),
                Value<String> language = const Value.absent(),
                Value<bool> highCarbEnabled = const Value.absent(),
                Value<String> cueConfirmation = const Value.absent(),
                Value<bool> routeBackup = const Value.absent(),
                Value<int?> consentVersion = const Value.absent(),
                Value<DateTime?> consentedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfilesCompanion(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                weightKg: weightKg,
                birthYear: birthYear,
                experienceLevel: experienceLevel,
                maxHeartRate: maxHeartRate,
                units: units,
                language: language,
                highCarbEnabled: highCarbEnabled,
                cueConfirmation: cueConfirmation,
                routeBackup: routeBackup,
                consentVersion: consentVersion,
                consentedAt: consentedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<String> id = const Value.absent(),
                required double weightKg,
                required int birthYear,
                Value<String> experienceLevel = const Value.absent(),
                Value<int?> maxHeartRate = const Value.absent(),
                Value<String> units = const Value.absent(),
                Value<String> language = const Value.absent(),
                Value<bool> highCarbEnabled = const Value.absent(),
                Value<String> cueConfirmation = const Value.absent(),
                Value<bool> routeBackup = const Value.absent(),
                Value<int?> consentVersion = const Value.absent(),
                Value<DateTime?> consentedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfilesCompanion.insert(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                weightKg: weightKg,
                birthYear: birthYear,
                experienceLevel: experienceLevel,
                maxHeartRate: maxHeartRate,
                units: units,
                language: language,
                highCarbEnabled: highCarbEnabled,
                cueConfirmation: cueConfirmation,
                routeBackup: routeBackup,
                consentVersion: consentVersion,
                consentedAt: consentedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProfilesTable, ProfileRow>(table),
                  BaseReferences<_$AppDatabase, $ProfilesTable, ProfileRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProfilesTable,
      ProfileRow,
      $$ProfilesTableFilterComposer,
      $$ProfilesTableOrderingComposer,
      $$ProfilesTableAnnotationComposer,
      $$ProfilesTableCreateCompanionBuilder,
      $$ProfilesTableUpdateCompanionBuilder,
      (ProfileRow, BaseReferences<_$AppDatabase, $ProfilesTable, ProfileRow>),
      ProfileRow,
      PrefetchHooks Function()
    >;
typedef $$SweatTestsTableCreateCompanionBuilder = SweatTestsCompanion Function({
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  required String id,
  required DateTime testedAt,
  required double weightBeforeKg,
  required double weightAfterKg,
  required int fluidDrunkMl,
  Value<int> urineMl,
  required int durationMin,
  Value<double?> heatIndexC,
  required double sweatRateLPerH,
  Value<int> rowid,
});
typedef $$SweatTestsTableUpdateCompanionBuilder = SweatTestsCompanion Function({
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  Value<String> id,
  Value<DateTime> testedAt,
  Value<double> weightBeforeKg,
  Value<double> weightAfterKg,
  Value<int> fluidDrunkMl,
  Value<int> urineMl,
  Value<int> durationMin,
  Value<double?> heatIndexC,
  Value<double> sweatRateLPerH,
  Value<int> rowid,
});

class $$SweatTestsTableFilterComposer
    extends Composer<_$AppDatabase, $SweatTestsTable> {
  $$SweatTestsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get testedAt => $composableBuilder(
    column: $table.testedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get weightBeforeKg => $composableBuilder(
    column: $table.weightBeforeKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get weightAfterKg => $composableBuilder(
    column: $table.weightAfterKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fluidDrunkMl => $composableBuilder(
    column: $table.fluidDrunkMl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get urineMl => $composableBuilder(
    column: $table.urineMl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMin => $composableBuilder(
    column: $table.durationMin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get heatIndexC => $composableBuilder(
    column: $table.heatIndexC,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get sweatRateLPerH => $composableBuilder(
    column: $table.sweatRateLPerH,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SweatTestsTableOrderingComposer
    extends Composer<_$AppDatabase, $SweatTestsTable> {
  $$SweatTestsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get testedAt => $composableBuilder(
    column: $table.testedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get weightBeforeKg => $composableBuilder(
    column: $table.weightBeforeKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get weightAfterKg => $composableBuilder(
    column: $table.weightAfterKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fluidDrunkMl => $composableBuilder(
    column: $table.fluidDrunkMl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get urineMl => $composableBuilder(
    column: $table.urineMl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMin => $composableBuilder(
    column: $table.durationMin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get heatIndexC => $composableBuilder(
    column: $table.heatIndexC,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get sweatRateLPerH => $composableBuilder(
    column: $table.sweatRateLPerH,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SweatTestsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SweatTestsTable> {
  $$SweatTestsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get testedAt =>
      $composableBuilder(column: $table.testedAt, builder: (column) => column);

  GeneratedColumn<double> get weightBeforeKg => $composableBuilder(
    column: $table.weightBeforeKg,
    builder: (column) => column,
  );

  GeneratedColumn<double> get weightAfterKg => $composableBuilder(
    column: $table.weightAfterKg,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fluidDrunkMl => $composableBuilder(
    column: $table.fluidDrunkMl,
    builder: (column) => column,
  );

  GeneratedColumn<int> get urineMl =>
      $composableBuilder(column: $table.urineMl, builder: (column) => column);

  GeneratedColumn<int> get durationMin => $composableBuilder(
    column: $table.durationMin,
    builder: (column) => column,
  );

  GeneratedColumn<double> get heatIndexC => $composableBuilder(
    column: $table.heatIndexC,
    builder: (column) => column,
  );

  GeneratedColumn<double> get sweatRateLPerH => $composableBuilder(
    column: $table.sweatRateLPerH,
    builder: (column) => column,
  );
}

class $$SweatTestsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SweatTestsTable,
          SweatTestRow,
          $$SweatTestsTableFilterComposer,
          $$SweatTestsTableOrderingComposer,
          $$SweatTestsTableAnnotationComposer,
          $$SweatTestsTableCreateCompanionBuilder,
          $$SweatTestsTableUpdateCompanionBuilder,
          (
            SweatTestRow,
            BaseReferences<_$AppDatabase, $SweatTestsTable, SweatTestRow>,
          ),
          SweatTestRow,
          PrefetchHooks Function()
        > {
  $$SweatTestsTableTableManager(_$AppDatabase db, $SweatTestsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SweatTestsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SweatTestsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SweatTestsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<DateTime> testedAt = const Value.absent(),
                Value<double> weightBeforeKg = const Value.absent(),
                Value<double> weightAfterKg = const Value.absent(),
                Value<int> fluidDrunkMl = const Value.absent(),
                Value<int> urineMl = const Value.absent(),
                Value<int> durationMin = const Value.absent(),
                Value<double?> heatIndexC = const Value.absent(),
                Value<double> sweatRateLPerH = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SweatTestsCompanion(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                testedAt: testedAt,
                weightBeforeKg: weightBeforeKg,
                weightAfterKg: weightAfterKg,
                fluidDrunkMl: fluidDrunkMl,
                urineMl: urineMl,
                durationMin: durationMin,
                heatIndexC: heatIndexC,
                sweatRateLPerH: sweatRateLPerH,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                required String id,
                required DateTime testedAt,
                required double weightBeforeKg,
                required double weightAfterKg,
                required int fluidDrunkMl,
                Value<int> urineMl = const Value.absent(),
                required int durationMin,
                Value<double?> heatIndexC = const Value.absent(),
                required double sweatRateLPerH,
                Value<int> rowid = const Value.absent(),
              }) => SweatTestsCompanion.insert(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                testedAt: testedAt,
                weightBeforeKg: weightBeforeKg,
                weightAfterKg: weightAfterKg,
                fluidDrunkMl: fluidDrunkMl,
                urineMl: urineMl,
                durationMin: durationMin,
                heatIndexC: heatIndexC,
                sweatRateLPerH: sweatRateLPerH,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SweatTestsTable, SweatTestRow>(table),
                  BaseReferences<_$AppDatabase, $SweatTestsTable, SweatTestRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SweatTestsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SweatTestsTable,
      SweatTestRow,
      $$SweatTestsTableFilterComposer,
      $$SweatTestsTableOrderingComposer,
      $$SweatTestsTableAnnotationComposer,
      $$SweatTestsTableCreateCompanionBuilder,
      $$SweatTestsTableUpdateCompanionBuilder,
      (
        SweatTestRow,
        BaseReferences<_$AppDatabase, $SweatTestsTable, SweatTestRow>,
      ),
      SweatTestRow,
      PrefetchHooks Function()
    >;
typedef $$FoodsTableCreateCompanionBuilder = FoodsCompanion Function({
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  required String id,
  Value<bool> builtIn,
  required String name,
  Value<String?> nameTl,
  required String portionLabel,
  Value<String?> portionLabelTl,
  required double carbsG,
  Value<int> sodiumMg,
  Value<int> fluidMl,
  Value<bool> isDrink,
  Value<int> rowid,
});
typedef $$FoodsTableUpdateCompanionBuilder = FoodsCompanion Function({
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  Value<String> id,
  Value<bool> builtIn,
  Value<String> name,
  Value<String?> nameTl,
  Value<String> portionLabel,
  Value<String?> portionLabelTl,
  Value<double> carbsG,
  Value<int> sodiumMg,
  Value<int> fluidMl,
  Value<bool> isDrink,
  Value<int> rowid,
});

class $$FoodsTableFilterComposer extends Composer<_$AppDatabase, $FoodsTable> {
  $$FoodsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get builtIn => $composableBuilder(
    column: $table.builtIn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameTl => $composableBuilder(
    column: $table.nameTl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get portionLabel => $composableBuilder(
    column: $table.portionLabel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get portionLabelTl => $composableBuilder(
    column: $table.portionLabelTl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get carbsG => $composableBuilder(
    column: $table.carbsG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sodiumMg => $composableBuilder(
    column: $table.sodiumMg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fluidMl => $composableBuilder(
    column: $table.fluidMl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDrink => $composableBuilder(
    column: $table.isDrink,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FoodsTableOrderingComposer
    extends Composer<_$AppDatabase, $FoodsTable> {
  $$FoodsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get builtIn => $composableBuilder(
    column: $table.builtIn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameTl => $composableBuilder(
    column: $table.nameTl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get portionLabel => $composableBuilder(
    column: $table.portionLabel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get portionLabelTl => $composableBuilder(
    column: $table.portionLabelTl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get carbsG => $composableBuilder(
    column: $table.carbsG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sodiumMg => $composableBuilder(
    column: $table.sodiumMg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fluidMl => $composableBuilder(
    column: $table.fluidMl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDrink => $composableBuilder(
    column: $table.isDrink,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FoodsTableAnnotationComposer
    extends Composer<_$AppDatabase, $FoodsTable> {
  $$FoodsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<bool> get builtIn =>
      $composableBuilder(column: $table.builtIn, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get nameTl =>
      $composableBuilder(column: $table.nameTl, builder: (column) => column);

  GeneratedColumn<String> get portionLabel => $composableBuilder(
    column: $table.portionLabel,
    builder: (column) => column,
  );

  GeneratedColumn<String> get portionLabelTl => $composableBuilder(
    column: $table.portionLabelTl,
    builder: (column) => column,
  );

  GeneratedColumn<double> get carbsG =>
      $composableBuilder(column: $table.carbsG, builder: (column) => column);

  GeneratedColumn<int> get sodiumMg =>
      $composableBuilder(column: $table.sodiumMg, builder: (column) => column);

  GeneratedColumn<int> get fluidMl =>
      $composableBuilder(column: $table.fluidMl, builder: (column) => column);

  GeneratedColumn<bool> get isDrink =>
      $composableBuilder(column: $table.isDrink, builder: (column) => column);
}

class $$FoodsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FoodsTable,
          FoodRow,
          $$FoodsTableFilterComposer,
          $$FoodsTableOrderingComposer,
          $$FoodsTableAnnotationComposer,
          $$FoodsTableCreateCompanionBuilder,
          $$FoodsTableUpdateCompanionBuilder,
          (FoodRow, BaseReferences<_$AppDatabase, $FoodsTable, FoodRow>),
          FoodRow,
          PrefetchHooks Function()
        > {
  $$FoodsTableTableManager(_$AppDatabase db, $FoodsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FoodsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FoodsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FoodsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<bool> builtIn = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> nameTl = const Value.absent(),
                Value<String> portionLabel = const Value.absent(),
                Value<String?> portionLabelTl = const Value.absent(),
                Value<double> carbsG = const Value.absent(),
                Value<int> sodiumMg = const Value.absent(),
                Value<int> fluidMl = const Value.absent(),
                Value<bool> isDrink = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FoodsCompanion(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                builtIn: builtIn,
                name: name,
                nameTl: nameTl,
                portionLabel: portionLabel,
                portionLabelTl: portionLabelTl,
                carbsG: carbsG,
                sodiumMg: sodiumMg,
                fluidMl: fluidMl,
                isDrink: isDrink,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                required String id,
                Value<bool> builtIn = const Value.absent(),
                required String name,
                Value<String?> nameTl = const Value.absent(),
                required String portionLabel,
                Value<String?> portionLabelTl = const Value.absent(),
                required double carbsG,
                Value<int> sodiumMg = const Value.absent(),
                Value<int> fluidMl = const Value.absent(),
                Value<bool> isDrink = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FoodsCompanion.insert(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                builtIn: builtIn,
                name: name,
                nameTl: nameTl,
                portionLabel: portionLabel,
                portionLabelTl: portionLabelTl,
                carbsG: carbsG,
                sodiumMg: sodiumMg,
                fluidMl: fluidMl,
                isDrink: isDrink,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FoodsTable, FoodRow>(table),
                  BaseReferences<_$AppDatabase, $FoodsTable, FoodRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FoodsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FoodsTable,
      FoodRow,
      $$FoodsTableFilterComposer,
      $$FoodsTableOrderingComposer,
      $$FoodsTableAnnotationComposer,
      $$FoodsTableCreateCompanionBuilder,
      $$FoodsTableUpdateCompanionBuilder,
      (FoodRow, BaseReferences<_$AppDatabase, $FoodsTable, FoodRow>),
      FoodRow,
      PrefetchHooks Function()
    >;
typedef $$RidePlansTableCreateCompanionBuilder = RidePlansCompanion Function({
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  required String id,
  required String name,
  required double distanceKm,
  required int climbM,
  required int plannedDurationMin,
  required DateTime startTime,
  required String intensity,
  required int bottles,
  required int bottleMl,
  Value<double?> heatIndexC,
  Value<String?> heatBand,
  required int carbTargetGPerH,
  required int fluidTargetMlPerH,
  Value<double?> weatherLat,
  Value<double?> weatherLon,
  Value<String?> heatForecast,
  Value<String?> routeProfile,
  Value<int> rowid,
});
typedef $$RidePlansTableUpdateCompanionBuilder = RidePlansCompanion Function({
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  Value<String> id,
  Value<String> name,
  Value<double> distanceKm,
  Value<int> climbM,
  Value<int> plannedDurationMin,
  Value<DateTime> startTime,
  Value<String> intensity,
  Value<int> bottles,
  Value<int> bottleMl,
  Value<double?> heatIndexC,
  Value<String?> heatBand,
  Value<int> carbTargetGPerH,
  Value<int> fluidTargetMlPerH,
  Value<double?> weatherLat,
  Value<double?> weatherLon,
  Value<String?> heatForecast,
  Value<String?> routeProfile,
  Value<int> rowid,
});

class $$RidePlansTableFilterComposer
    extends Composer<_$AppDatabase, $RidePlansTable> {
  $$RidePlansTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceKm => $composableBuilder(
    column: $table.distanceKm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get climbM => $composableBuilder(
    column: $table.climbM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get plannedDurationMin => $composableBuilder(
    column: $table.plannedDurationMin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get intensity => $composableBuilder(
    column: $table.intensity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bottles => $composableBuilder(
    column: $table.bottles,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bottleMl => $composableBuilder(
    column: $table.bottleMl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get heatIndexC => $composableBuilder(
    column: $table.heatIndexC,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get heatBand => $composableBuilder(
    column: $table.heatBand,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get carbTargetGPerH => $composableBuilder(
    column: $table.carbTargetGPerH,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fluidTargetMlPerH => $composableBuilder(
    column: $table.fluidTargetMlPerH,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get weatherLat => $composableBuilder(
    column: $table.weatherLat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get weatherLon => $composableBuilder(
    column: $table.weatherLon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get heatForecast => $composableBuilder(
    column: $table.heatForecast,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get routeProfile => $composableBuilder(
    column: $table.routeProfile,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RidePlansTableOrderingComposer
    extends Composer<_$AppDatabase, $RidePlansTable> {
  $$RidePlansTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceKm => $composableBuilder(
    column: $table.distanceKm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get climbM => $composableBuilder(
    column: $table.climbM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get plannedDurationMin => $composableBuilder(
    column: $table.plannedDurationMin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get intensity => $composableBuilder(
    column: $table.intensity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bottles => $composableBuilder(
    column: $table.bottles,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bottleMl => $composableBuilder(
    column: $table.bottleMl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get heatIndexC => $composableBuilder(
    column: $table.heatIndexC,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get heatBand => $composableBuilder(
    column: $table.heatBand,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get carbTargetGPerH => $composableBuilder(
    column: $table.carbTargetGPerH,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fluidTargetMlPerH => $composableBuilder(
    column: $table.fluidTargetMlPerH,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get weatherLat => $composableBuilder(
    column: $table.weatherLat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get weatherLon => $composableBuilder(
    column: $table.weatherLon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get heatForecast => $composableBuilder(
    column: $table.heatForecast,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get routeProfile => $composableBuilder(
    column: $table.routeProfile,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RidePlansTableAnnotationComposer
    extends Composer<_$AppDatabase, $RidePlansTable> {
  $$RidePlansTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<double> get distanceKm => $composableBuilder(
    column: $table.distanceKm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get climbM =>
      $composableBuilder(column: $table.climbM, builder: (column) => column);

  GeneratedColumn<int> get plannedDurationMin => $composableBuilder(
    column: $table.plannedDurationMin,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<String> get intensity =>
      $composableBuilder(column: $table.intensity, builder: (column) => column);

  GeneratedColumn<int> get bottles =>
      $composableBuilder(column: $table.bottles, builder: (column) => column);

  GeneratedColumn<int> get bottleMl =>
      $composableBuilder(column: $table.bottleMl, builder: (column) => column);

  GeneratedColumn<double> get heatIndexC => $composableBuilder(
    column: $table.heatIndexC,
    builder: (column) => column,
  );

  GeneratedColumn<String> get heatBand =>
      $composableBuilder(column: $table.heatBand, builder: (column) => column);

  GeneratedColumn<int> get carbTargetGPerH => $composableBuilder(
    column: $table.carbTargetGPerH,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fluidTargetMlPerH => $composableBuilder(
    column: $table.fluidTargetMlPerH,
    builder: (column) => column,
  );

  GeneratedColumn<double> get weatherLat => $composableBuilder(
    column: $table.weatherLat,
    builder: (column) => column,
  );

  GeneratedColumn<double> get weatherLon => $composableBuilder(
    column: $table.weatherLon,
    builder: (column) => column,
  );

  GeneratedColumn<String> get heatForecast => $composableBuilder(
    column: $table.heatForecast,
    builder: (column) => column,
  );

  GeneratedColumn<String> get routeProfile => $composableBuilder(
    column: $table.routeProfile,
    builder: (column) => column,
  );
}

class $$RidePlansTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RidePlansTable,
          RidePlanRow,
          $$RidePlansTableFilterComposer,
          $$RidePlansTableOrderingComposer,
          $$RidePlansTableAnnotationComposer,
          $$RidePlansTableCreateCompanionBuilder,
          $$RidePlansTableUpdateCompanionBuilder,
          (
            RidePlanRow,
            BaseReferences<_$AppDatabase, $RidePlansTable, RidePlanRow>,
          ),
          RidePlanRow,
          PrefetchHooks Function()
        > {
  $$RidePlansTableTableManager(_$AppDatabase db, $RidePlansTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RidePlansTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RidePlansTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RidePlansTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<double> distanceKm = const Value.absent(),
                Value<int> climbM = const Value.absent(),
                Value<int> plannedDurationMin = const Value.absent(),
                Value<DateTime> startTime = const Value.absent(),
                Value<String> intensity = const Value.absent(),
                Value<int> bottles = const Value.absent(),
                Value<int> bottleMl = const Value.absent(),
                Value<double?> heatIndexC = const Value.absent(),
                Value<String?> heatBand = const Value.absent(),
                Value<int> carbTargetGPerH = const Value.absent(),
                Value<int> fluidTargetMlPerH = const Value.absent(),
                Value<double?> weatherLat = const Value.absent(),
                Value<double?> weatherLon = const Value.absent(),
                Value<String?> heatForecast = const Value.absent(),
                Value<String?> routeProfile = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RidePlansCompanion(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                name: name,
                distanceKm: distanceKm,
                climbM: climbM,
                plannedDurationMin: plannedDurationMin,
                startTime: startTime,
                intensity: intensity,
                bottles: bottles,
                bottleMl: bottleMl,
                heatIndexC: heatIndexC,
                heatBand: heatBand,
                carbTargetGPerH: carbTargetGPerH,
                fluidTargetMlPerH: fluidTargetMlPerH,
                weatherLat: weatherLat,
                weatherLon: weatherLon,
                heatForecast: heatForecast,
                routeProfile: routeProfile,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                required String id,
                required String name,
                required double distanceKm,
                required int climbM,
                required int plannedDurationMin,
                required DateTime startTime,
                required String intensity,
                required int bottles,
                required int bottleMl,
                Value<double?> heatIndexC = const Value.absent(),
                Value<String?> heatBand = const Value.absent(),
                required int carbTargetGPerH,
                required int fluidTargetMlPerH,
                Value<double?> weatherLat = const Value.absent(),
                Value<double?> weatherLon = const Value.absent(),
                Value<String?> heatForecast = const Value.absent(),
                Value<String?> routeProfile = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RidePlansCompanion.insert(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                name: name,
                distanceKm: distanceKm,
                climbM: climbM,
                plannedDurationMin: plannedDurationMin,
                startTime: startTime,
                intensity: intensity,
                bottles: bottles,
                bottleMl: bottleMl,
                heatIndexC: heatIndexC,
                heatBand: heatBand,
                carbTargetGPerH: carbTargetGPerH,
                fluidTargetMlPerH: fluidTargetMlPerH,
                weatherLat: weatherLat,
                weatherLon: weatherLon,
                heatForecast: heatForecast,
                routeProfile: routeProfile,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RidePlansTable, RidePlanRow>(table),
                  BaseReferences<_$AppDatabase, $RidePlansTable, RidePlanRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RidePlansTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RidePlansTable,
      RidePlanRow,
      $$RidePlansTableFilterComposer,
      $$RidePlansTableOrderingComposer,
      $$RidePlansTableAnnotationComposer,
      $$RidePlansTableCreateCompanionBuilder,
      $$RidePlansTableUpdateCompanionBuilder,
      (
        RidePlanRow,
        BaseReferences<_$AppDatabase, $RidePlansTable, RidePlanRow>,
      ),
      RidePlanRow,
      PrefetchHooks Function()
    >;
typedef $$PlanItemsTableCreateCompanionBuilder = PlanItemsCompanion Function({
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  required String id,
  required String planId,
  required String foodId,
  required double quantity,
  Value<int> rowid,
});
typedef $$PlanItemsTableUpdateCompanionBuilder = PlanItemsCompanion Function({
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  Value<String> id,
  Value<String> planId,
  Value<String> foodId,
  Value<double> quantity,
  Value<int> rowid,
});

class $$PlanItemsTableFilterComposer
    extends Composer<_$AppDatabase, $PlanItemsTable> {
  $$PlanItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get planId => $composableBuilder(
    column: $table.planId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get foodId => $composableBuilder(
    column: $table.foodId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlanItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $PlanItemsTable> {
  $$PlanItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get planId => $composableBuilder(
    column: $table.planId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get foodId => $composableBuilder(
    column: $table.foodId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlanItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlanItemsTable> {
  $$PlanItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get planId =>
      $composableBuilder(column: $table.planId, builder: (column) => column);

  GeneratedColumn<String> get foodId =>
      $composableBuilder(column: $table.foodId, builder: (column) => column);

  GeneratedColumn<double> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);
}

class $$PlanItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlanItemsTable,
          PlanItemRow,
          $$PlanItemsTableFilterComposer,
          $$PlanItemsTableOrderingComposer,
          $$PlanItemsTableAnnotationComposer,
          $$PlanItemsTableCreateCompanionBuilder,
          $$PlanItemsTableUpdateCompanionBuilder,
          (
            PlanItemRow,
            BaseReferences<_$AppDatabase, $PlanItemsTable, PlanItemRow>,
          ),
          PlanItemRow,
          PrefetchHooks Function()
        > {
  $$PlanItemsTableTableManager(_$AppDatabase db, $PlanItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlanItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlanItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlanItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> planId = const Value.absent(),
                Value<String> foodId = const Value.absent(),
                Value<double> quantity = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlanItemsCompanion(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                planId: planId,
                foodId: foodId,
                quantity: quantity,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                required String id,
                required String planId,
                required String foodId,
                required double quantity,
                Value<int> rowid = const Value.absent(),
              }) => PlanItemsCompanion.insert(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                planId: planId,
                foodId: foodId,
                quantity: quantity,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlanItemsTable, PlanItemRow>(table),
                  BaseReferences<_$AppDatabase, $PlanItemsTable, PlanItemRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlanItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlanItemsTable,
      PlanItemRow,
      $$PlanItemsTableFilterComposer,
      $$PlanItemsTableOrderingComposer,
      $$PlanItemsTableAnnotationComposer,
      $$PlanItemsTableCreateCompanionBuilder,
      $$PlanItemsTableUpdateCompanionBuilder,
      (
        PlanItemRow,
        BaseReferences<_$AppDatabase, $PlanItemsTable, PlanItemRow>,
      ),
      PlanItemRow,
      PrefetchHooks Function()
    >;
typedef $$RidesTableCreateCompanionBuilder = RidesCompanion Function({
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  required String id,
  Value<String?> planId,
  required DateTime startedAt,
  Value<DateTime?> endedAt,
  Value<int> movingSeconds,
  Value<double> distanceKm,
  Value<int> climbM,
  Value<int?> energyKcalLow,
  Value<int?> energyKcalHigh,
  Value<int> carbTargetG,
  Value<int> fluidTargetMl,
  Value<int?> fuelingScore,
  Value<String?> heatBand,
  Value<bool?> ranOutOfEnergy,
  Value<bool?> stomachTrouble,
  Value<String?> lesson,
  Value<String> status,
  Value<String> name,
  Value<String?> setupJson,
  Value<String?> engineJson,
  Value<double> carbsG,
  Value<double> fluidMl,
  Value<int> carbGPerH,
  Value<bool> fullyFueled,
  Value<int> rowid,
});
typedef $$RidesTableUpdateCompanionBuilder = RidesCompanion Function({
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  Value<String> id,
  Value<String?> planId,
  Value<DateTime> startedAt,
  Value<DateTime?> endedAt,
  Value<int> movingSeconds,
  Value<double> distanceKm,
  Value<int> climbM,
  Value<int?> energyKcalLow,
  Value<int?> energyKcalHigh,
  Value<int> carbTargetG,
  Value<int> fluidTargetMl,
  Value<int?> fuelingScore,
  Value<String?> heatBand,
  Value<bool?> ranOutOfEnergy,
  Value<bool?> stomachTrouble,
  Value<String?> lesson,
  Value<String> status,
  Value<String> name,
  Value<String?> setupJson,
  Value<String?> engineJson,
  Value<double> carbsG,
  Value<double> fluidMl,
  Value<int> carbGPerH,
  Value<bool> fullyFueled,
  Value<int> rowid,
});

class $$RidesTableFilterComposer extends Composer<_$AppDatabase, $RidesTable> {
  $$RidesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get planId => $composableBuilder(
    column: $table.planId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get movingSeconds => $composableBuilder(
    column: $table.movingSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceKm => $composableBuilder(
    column: $table.distanceKm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get climbM => $composableBuilder(
    column: $table.climbM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get energyKcalLow => $composableBuilder(
    column: $table.energyKcalLow,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get energyKcalHigh => $composableBuilder(
    column: $table.energyKcalHigh,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get carbTargetG => $composableBuilder(
    column: $table.carbTargetG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fluidTargetMl => $composableBuilder(
    column: $table.fluidTargetMl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fuelingScore => $composableBuilder(
    column: $table.fuelingScore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get heatBand => $composableBuilder(
    column: $table.heatBand,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get ranOutOfEnergy => $composableBuilder(
    column: $table.ranOutOfEnergy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get stomachTrouble => $composableBuilder(
    column: $table.stomachTrouble,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lesson => $composableBuilder(
    column: $table.lesson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get setupJson => $composableBuilder(
    column: $table.setupJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get engineJson => $composableBuilder(
    column: $table.engineJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get carbsG => $composableBuilder(
    column: $table.carbsG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get fluidMl => $composableBuilder(
    column: $table.fluidMl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get carbGPerH => $composableBuilder(
    column: $table.carbGPerH,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get fullyFueled => $composableBuilder(
    column: $table.fullyFueled,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RidesTableOrderingComposer
    extends Composer<_$AppDatabase, $RidesTable> {
  $$RidesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get planId => $composableBuilder(
    column: $table.planId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get movingSeconds => $composableBuilder(
    column: $table.movingSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceKm => $composableBuilder(
    column: $table.distanceKm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get climbM => $composableBuilder(
    column: $table.climbM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get energyKcalLow => $composableBuilder(
    column: $table.energyKcalLow,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get energyKcalHigh => $composableBuilder(
    column: $table.energyKcalHigh,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get carbTargetG => $composableBuilder(
    column: $table.carbTargetG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fluidTargetMl => $composableBuilder(
    column: $table.fluidTargetMl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fuelingScore => $composableBuilder(
    column: $table.fuelingScore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get heatBand => $composableBuilder(
    column: $table.heatBand,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get ranOutOfEnergy => $composableBuilder(
    column: $table.ranOutOfEnergy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get stomachTrouble => $composableBuilder(
    column: $table.stomachTrouble,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lesson => $composableBuilder(
    column: $table.lesson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get setupJson => $composableBuilder(
    column: $table.setupJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get engineJson => $composableBuilder(
    column: $table.engineJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get carbsG => $composableBuilder(
    column: $table.carbsG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get fluidMl => $composableBuilder(
    column: $table.fluidMl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get carbGPerH => $composableBuilder(
    column: $table.carbGPerH,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get fullyFueled => $composableBuilder(
    column: $table.fullyFueled,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RidesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RidesTable> {
  $$RidesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get planId =>
      $composableBuilder(column: $table.planId, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<int> get movingSeconds => $composableBuilder(
    column: $table.movingSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<double> get distanceKm => $composableBuilder(
    column: $table.distanceKm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get climbM =>
      $composableBuilder(column: $table.climbM, builder: (column) => column);

  GeneratedColumn<int> get energyKcalLow => $composableBuilder(
    column: $table.energyKcalLow,
    builder: (column) => column,
  );

  GeneratedColumn<int> get energyKcalHigh => $composableBuilder(
    column: $table.energyKcalHigh,
    builder: (column) => column,
  );

  GeneratedColumn<int> get carbTargetG => $composableBuilder(
    column: $table.carbTargetG,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fluidTargetMl => $composableBuilder(
    column: $table.fluidTargetMl,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fuelingScore => $composableBuilder(
    column: $table.fuelingScore,
    builder: (column) => column,
  );

  GeneratedColumn<String> get heatBand =>
      $composableBuilder(column: $table.heatBand, builder: (column) => column);

  GeneratedColumn<bool> get ranOutOfEnergy => $composableBuilder(
    column: $table.ranOutOfEnergy,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get stomachTrouble => $composableBuilder(
    column: $table.stomachTrouble,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lesson =>
      $composableBuilder(column: $table.lesson, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get setupJson =>
      $composableBuilder(column: $table.setupJson, builder: (column) => column);

  GeneratedColumn<String> get engineJson => $composableBuilder(
    column: $table.engineJson,
    builder: (column) => column,
  );

  GeneratedColumn<double> get carbsG =>
      $composableBuilder(column: $table.carbsG, builder: (column) => column);

  GeneratedColumn<double> get fluidMl =>
      $composableBuilder(column: $table.fluidMl, builder: (column) => column);

  GeneratedColumn<int> get carbGPerH =>
      $composableBuilder(column: $table.carbGPerH, builder: (column) => column);

  GeneratedColumn<bool> get fullyFueled => $composableBuilder(
    column: $table.fullyFueled,
    builder: (column) => column,
  );
}

class $$RidesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RidesTable,
          RideRow,
          $$RidesTableFilterComposer,
          $$RidesTableOrderingComposer,
          $$RidesTableAnnotationComposer,
          $$RidesTableCreateCompanionBuilder,
          $$RidesTableUpdateCompanionBuilder,
          (RideRow, BaseReferences<_$AppDatabase, $RidesTable, RideRow>),
          RideRow,
          PrefetchHooks Function()
        > {
  $$RidesTableTableManager(_$AppDatabase db, $RidesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RidesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RidesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RidesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String?> planId = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime?> endedAt = const Value.absent(),
                Value<int> movingSeconds = const Value.absent(),
                Value<double> distanceKm = const Value.absent(),
                Value<int> climbM = const Value.absent(),
                Value<int?> energyKcalLow = const Value.absent(),
                Value<int?> energyKcalHigh = const Value.absent(),
                Value<int> carbTargetG = const Value.absent(),
                Value<int> fluidTargetMl = const Value.absent(),
                Value<int?> fuelingScore = const Value.absent(),
                Value<String?> heatBand = const Value.absent(),
                Value<bool?> ranOutOfEnergy = const Value.absent(),
                Value<bool?> stomachTrouble = const Value.absent(),
                Value<String?> lesson = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> setupJson = const Value.absent(),
                Value<String?> engineJson = const Value.absent(),
                Value<double> carbsG = const Value.absent(),
                Value<double> fluidMl = const Value.absent(),
                Value<int> carbGPerH = const Value.absent(),
                Value<bool> fullyFueled = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RidesCompanion(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                planId: planId,
                startedAt: startedAt,
                endedAt: endedAt,
                movingSeconds: movingSeconds,
                distanceKm: distanceKm,
                climbM: climbM,
                energyKcalLow: energyKcalLow,
                energyKcalHigh: energyKcalHigh,
                carbTargetG: carbTargetG,
                fluidTargetMl: fluidTargetMl,
                fuelingScore: fuelingScore,
                heatBand: heatBand,
                ranOutOfEnergy: ranOutOfEnergy,
                stomachTrouble: stomachTrouble,
                lesson: lesson,
                status: status,
                name: name,
                setupJson: setupJson,
                engineJson: engineJson,
                carbsG: carbsG,
                fluidMl: fluidMl,
                carbGPerH: carbGPerH,
                fullyFueled: fullyFueled,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                required String id,
                Value<String?> planId = const Value.absent(),
                required DateTime startedAt,
                Value<DateTime?> endedAt = const Value.absent(),
                Value<int> movingSeconds = const Value.absent(),
                Value<double> distanceKm = const Value.absent(),
                Value<int> climbM = const Value.absent(),
                Value<int?> energyKcalLow = const Value.absent(),
                Value<int?> energyKcalHigh = const Value.absent(),
                Value<int> carbTargetG = const Value.absent(),
                Value<int> fluidTargetMl = const Value.absent(),
                Value<int?> fuelingScore = const Value.absent(),
                Value<String?> heatBand = const Value.absent(),
                Value<bool?> ranOutOfEnergy = const Value.absent(),
                Value<bool?> stomachTrouble = const Value.absent(),
                Value<String?> lesson = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> setupJson = const Value.absent(),
                Value<String?> engineJson = const Value.absent(),
                Value<double> carbsG = const Value.absent(),
                Value<double> fluidMl = const Value.absent(),
                Value<int> carbGPerH = const Value.absent(),
                Value<bool> fullyFueled = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RidesCompanion.insert(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                planId: planId,
                startedAt: startedAt,
                endedAt: endedAt,
                movingSeconds: movingSeconds,
                distanceKm: distanceKm,
                climbM: climbM,
                energyKcalLow: energyKcalLow,
                energyKcalHigh: energyKcalHigh,
                carbTargetG: carbTargetG,
                fluidTargetMl: fluidTargetMl,
                fuelingScore: fuelingScore,
                heatBand: heatBand,
                ranOutOfEnergy: ranOutOfEnergy,
                stomachTrouble: stomachTrouble,
                lesson: lesson,
                status: status,
                name: name,
                setupJson: setupJson,
                engineJson: engineJson,
                carbsG: carbsG,
                fluidMl: fluidMl,
                carbGPerH: carbGPerH,
                fullyFueled: fullyFueled,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RidesTable, RideRow>(table),
                  BaseReferences<_$AppDatabase, $RidesTable, RideRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RidesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RidesTable,
      RideRow,
      $$RidesTableFilterComposer,
      $$RidesTableOrderingComposer,
      $$RidesTableAnnotationComposer,
      $$RidesTableCreateCompanionBuilder,
      $$RidesTableUpdateCompanionBuilder,
      (RideRow, BaseReferences<_$AppDatabase, $RidesTable, RideRow>),
      RideRow,
      PrefetchHooks Function()
    >;
typedef $$CuesTableCreateCompanionBuilder = CuesCompanion Function({
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  required String id,
  required String rideId,
  required int rideClockS,
  required DateTime issuedAt,
  required String kind,
  required String priority,
  required String cueText,
  Value<double> carbsG,
  Value<int> fluidMl,
  Value<String> status,
  Value<bool> assumed,
  Value<String> engineId,
  Value<int> rowid,
});
typedef $$CuesTableUpdateCompanionBuilder = CuesCompanion Function({
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  Value<String> id,
  Value<String> rideId,
  Value<int> rideClockS,
  Value<DateTime> issuedAt,
  Value<String> kind,
  Value<String> priority,
  Value<String> cueText,
  Value<double> carbsG,
  Value<int> fluidMl,
  Value<String> status,
  Value<bool> assumed,
  Value<String> engineId,
  Value<int> rowid,
});

class $$CuesTableFilterComposer extends Composer<_$AppDatabase, $CuesTable> {
  $$CuesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rideId => $composableBuilder(
    column: $table.rideId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rideClockS => $composableBuilder(
    column: $table.rideClockS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get issuedAt => $composableBuilder(
    column: $table.issuedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cueText => $composableBuilder(
    column: $table.cueText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get carbsG => $composableBuilder(
    column: $table.carbsG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fluidMl => $composableBuilder(
    column: $table.fluidMl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get assumed => $composableBuilder(
    column: $table.assumed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get engineId => $composableBuilder(
    column: $table.engineId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CuesTableOrderingComposer extends Composer<_$AppDatabase, $CuesTable> {
  $$CuesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rideId => $composableBuilder(
    column: $table.rideId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rideClockS => $composableBuilder(
    column: $table.rideClockS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get issuedAt => $composableBuilder(
    column: $table.issuedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cueText => $composableBuilder(
    column: $table.cueText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get carbsG => $composableBuilder(
    column: $table.carbsG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fluidMl => $composableBuilder(
    column: $table.fluidMl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get assumed => $composableBuilder(
    column: $table.assumed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get engineId => $composableBuilder(
    column: $table.engineId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CuesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CuesTable> {
  $$CuesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get rideId =>
      $composableBuilder(column: $table.rideId, builder: (column) => column);

  GeneratedColumn<int> get rideClockS => $composableBuilder(
    column: $table.rideClockS,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get issuedAt =>
      $composableBuilder(column: $table.issuedAt, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<String> get cueText =>
      $composableBuilder(column: $table.cueText, builder: (column) => column);

  GeneratedColumn<double> get carbsG =>
      $composableBuilder(column: $table.carbsG, builder: (column) => column);

  GeneratedColumn<int> get fluidMl =>
      $composableBuilder(column: $table.fluidMl, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<bool> get assumed =>
      $composableBuilder(column: $table.assumed, builder: (column) => column);

  GeneratedColumn<String> get engineId =>
      $composableBuilder(column: $table.engineId, builder: (column) => column);
}

class $$CuesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CuesTable,
          CueRow,
          $$CuesTableFilterComposer,
          $$CuesTableOrderingComposer,
          $$CuesTableAnnotationComposer,
          $$CuesTableCreateCompanionBuilder,
          $$CuesTableUpdateCompanionBuilder,
          (CueRow, BaseReferences<_$AppDatabase, $CuesTable, CueRow>),
          CueRow,
          PrefetchHooks Function()
        > {
  $$CuesTableTableManager(_$AppDatabase db, $CuesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CuesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CuesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CuesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> rideId = const Value.absent(),
                Value<int> rideClockS = const Value.absent(),
                Value<DateTime> issuedAt = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> priority = const Value.absent(),
                Value<String> cueText = const Value.absent(),
                Value<double> carbsG = const Value.absent(),
                Value<int> fluidMl = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<bool> assumed = const Value.absent(),
                Value<String> engineId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CuesCompanion(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                rideId: rideId,
                rideClockS: rideClockS,
                issuedAt: issuedAt,
                kind: kind,
                priority: priority,
                cueText: cueText,
                carbsG: carbsG,
                fluidMl: fluidMl,
                status: status,
                assumed: assumed,
                engineId: engineId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                required String id,
                required String rideId,
                required int rideClockS,
                required DateTime issuedAt,
                required String kind,
                required String priority,
                required String cueText,
                Value<double> carbsG = const Value.absent(),
                Value<int> fluidMl = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<bool> assumed = const Value.absent(),
                Value<String> engineId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CuesCompanion.insert(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                rideId: rideId,
                rideClockS: rideClockS,
                issuedAt: issuedAt,
                kind: kind,
                priority: priority,
                cueText: cueText,
                carbsG: carbsG,
                fluidMl: fluidMl,
                status: status,
                assumed: assumed,
                engineId: engineId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CuesTable, CueRow>(table),
                  BaseReferences<_$AppDatabase, $CuesTable, CueRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CuesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CuesTable,
      CueRow,
      $$CuesTableFilterComposer,
      $$CuesTableOrderingComposer,
      $$CuesTableAnnotationComposer,
      $$CuesTableCreateCompanionBuilder,
      $$CuesTableUpdateCompanionBuilder,
      (CueRow, BaseReferences<_$AppDatabase, $CuesTable, CueRow>),
      CueRow,
      PrefetchHooks Function()
    >;
typedef $$IntakeLogsTableCreateCompanionBuilder = IntakeLogsCompanion Function({
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  required String id,
  required String rideId,
  required DateTime at,
  required int rideClockS,
  Value<String?> foodId,
  Value<double> carbsG,
  Value<int> fluidMl,
  Value<int> sodiumMg,
  required String source,
  Value<int> rowid,
});
typedef $$IntakeLogsTableUpdateCompanionBuilder = IntakeLogsCompanion Function({
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  Value<String> id,
  Value<String> rideId,
  Value<DateTime> at,
  Value<int> rideClockS,
  Value<String?> foodId,
  Value<double> carbsG,
  Value<int> fluidMl,
  Value<int> sodiumMg,
  Value<String> source,
  Value<int> rowid,
});

class $$IntakeLogsTableFilterComposer
    extends Composer<_$AppDatabase, $IntakeLogsTable> {
  $$IntakeLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rideId => $composableBuilder(
    column: $table.rideId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rideClockS => $composableBuilder(
    column: $table.rideClockS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get foodId => $composableBuilder(
    column: $table.foodId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get carbsG => $composableBuilder(
    column: $table.carbsG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fluidMl => $composableBuilder(
    column: $table.fluidMl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sodiumMg => $composableBuilder(
    column: $table.sodiumMg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );
}

class $$IntakeLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $IntakeLogsTable> {
  $$IntakeLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rideId => $composableBuilder(
    column: $table.rideId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rideClockS => $composableBuilder(
    column: $table.rideClockS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get foodId => $composableBuilder(
    column: $table.foodId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get carbsG => $composableBuilder(
    column: $table.carbsG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fluidMl => $composableBuilder(
    column: $table.fluidMl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sodiumMg => $composableBuilder(
    column: $table.sodiumMg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$IntakeLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $IntakeLogsTable> {
  $$IntakeLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get rideId =>
      $composableBuilder(column: $table.rideId, builder: (column) => column);

  GeneratedColumn<DateTime> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<int> get rideClockS => $composableBuilder(
    column: $table.rideClockS,
    builder: (column) => column,
  );

  GeneratedColumn<String> get foodId =>
      $composableBuilder(column: $table.foodId, builder: (column) => column);

  GeneratedColumn<double> get carbsG =>
      $composableBuilder(column: $table.carbsG, builder: (column) => column);

  GeneratedColumn<int> get fluidMl =>
      $composableBuilder(column: $table.fluidMl, builder: (column) => column);

  GeneratedColumn<int> get sodiumMg =>
      $composableBuilder(column: $table.sodiumMg, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);
}

class $$IntakeLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $IntakeLogsTable,
          IntakeLogRow,
          $$IntakeLogsTableFilterComposer,
          $$IntakeLogsTableOrderingComposer,
          $$IntakeLogsTableAnnotationComposer,
          $$IntakeLogsTableCreateCompanionBuilder,
          $$IntakeLogsTableUpdateCompanionBuilder,
          (
            IntakeLogRow,
            BaseReferences<_$AppDatabase, $IntakeLogsTable, IntakeLogRow>,
          ),
          IntakeLogRow,
          PrefetchHooks Function()
        > {
  $$IntakeLogsTableTableManager(_$AppDatabase db, $IntakeLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$IntakeLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$IntakeLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$IntakeLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> rideId = const Value.absent(),
                Value<DateTime> at = const Value.absent(),
                Value<int> rideClockS = const Value.absent(),
                Value<String?> foodId = const Value.absent(),
                Value<double> carbsG = const Value.absent(),
                Value<int> fluidMl = const Value.absent(),
                Value<int> sodiumMg = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => IntakeLogsCompanion(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                rideId: rideId,
                at: at,
                rideClockS: rideClockS,
                foodId: foodId,
                carbsG: carbsG,
                fluidMl: fluidMl,
                sodiumMg: sodiumMg,
                source: source,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                required String id,
                required String rideId,
                required DateTime at,
                required int rideClockS,
                Value<String?> foodId = const Value.absent(),
                Value<double> carbsG = const Value.absent(),
                Value<int> fluidMl = const Value.absent(),
                Value<int> sodiumMg = const Value.absent(),
                required String source,
                Value<int> rowid = const Value.absent(),
              }) => IntakeLogsCompanion.insert(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                id: id,
                rideId: rideId,
                at: at,
                rideClockS: rideClockS,
                foodId: foodId,
                carbsG: carbsG,
                fluidMl: fluidMl,
                sodiumMg: sodiumMg,
                source: source,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$IntakeLogsTable, IntakeLogRow>(table),
                  BaseReferences<_$AppDatabase, $IntakeLogsTable, IntakeLogRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$IntakeLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $IntakeLogsTable,
      IntakeLogRow,
      $$IntakeLogsTableFilterComposer,
      $$IntakeLogsTableOrderingComposer,
      $$IntakeLogsTableAnnotationComposer,
      $$IntakeLogsTableCreateCompanionBuilder,
      $$IntakeLogsTableUpdateCompanionBuilder,
      (
        IntakeLogRow,
        BaseReferences<_$AppDatabase, $IntakeLogsTable, IntakeLogRow>,
      ),
      IntakeLogRow,
      PrefetchHooks Function()
    >;
typedef $$WeightLogsTableCreateCompanionBuilder = WeightLogsCompanion Function({
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  required String loggedOn,
  required double weightKg,
  Value<int> rowid,
});
typedef $$WeightLogsTableUpdateCompanionBuilder = WeightLogsCompanion Function({
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<DateTime?> syncedAt,
  Value<bool> dirty,
  Value<String> loggedOn,
  Value<double> weightKg,
  Value<int> rowid,
});

class $$WeightLogsTableFilterComposer
    extends Composer<_$AppDatabase, $WeightLogsTable> {
  $$WeightLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loggedOn => $composableBuilder(
    column: $table.loggedOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WeightLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $WeightLogsTable> {
  $$WeightLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loggedOn => $composableBuilder(
    column: $table.loggedOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WeightLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WeightLogsTable> {
  $$WeightLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  GeneratedColumn<String> get loggedOn =>
      $composableBuilder(column: $table.loggedOn, builder: (column) => column);

  GeneratedColumn<double> get weightKg =>
      $composableBuilder(column: $table.weightKg, builder: (column) => column);
}

class $$WeightLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WeightLogsTable,
          WeightLogRow,
          $$WeightLogsTableFilterComposer,
          $$WeightLogsTableOrderingComposer,
          $$WeightLogsTableAnnotationComposer,
          $$WeightLogsTableCreateCompanionBuilder,
          $$WeightLogsTableUpdateCompanionBuilder,
          (
            WeightLogRow,
            BaseReferences<_$AppDatabase, $WeightLogsTable, WeightLogRow>,
          ),
          WeightLogRow,
          PrefetchHooks Function()
        > {
  $$WeightLogsTableTableManager(_$AppDatabase db, $WeightLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WeightLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WeightLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WeightLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<String> loggedOn = const Value.absent(),
                Value<double> weightKg = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WeightLogsCompanion(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                loggedOn: loggedOn,
                weightKg: weightKg,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime?> syncedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                required String loggedOn,
                required double weightKg,
                Value<int> rowid = const Value.absent(),
              }) => WeightLogsCompanion.insert(
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                syncedAt: syncedAt,
                dirty: dirty,
                loggedOn: loggedOn,
                weightKg: weightKg,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WeightLogsTable, WeightLogRow>(table),
                  BaseReferences<_$AppDatabase, $WeightLogsTable, WeightLogRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WeightLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WeightLogsTable,
      WeightLogRow,
      $$WeightLogsTableFilterComposer,
      $$WeightLogsTableOrderingComposer,
      $$WeightLogsTableAnnotationComposer,
      $$WeightLogsTableCreateCompanionBuilder,
      $$WeightLogsTableUpdateCompanionBuilder,
      (
        WeightLogRow,
        BaseReferences<_$AppDatabase, $WeightLogsTable, WeightLogRow>,
      ),
      WeightLogRow,
      PrefetchHooks Function()
    >;
typedef $$RideSamplesTableCreateCompanionBuilder =
    RideSamplesCompanion Function({
      required String rideId,
      required int tS,
      required double lat,
      required double lon,
      Value<double?> altitudeM,
      Value<double?> speedMps,
      Value<int?> heartRate,
      Value<bool> uploaded,
      Value<int> rowid,
    });
typedef $$RideSamplesTableUpdateCompanionBuilder =
    RideSamplesCompanion Function({
      Value<String> rideId,
      Value<int> tS,
      Value<double> lat,
      Value<double> lon,
      Value<double?> altitudeM,
      Value<double?> speedMps,
      Value<int?> heartRate,
      Value<bool> uploaded,
      Value<int> rowid,
    });

class $$RideSamplesTableFilterComposer
    extends Composer<_$AppDatabase, $RideSamplesTable> {
  $$RideSamplesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get rideId => $composableBuilder(
    column: $table.rideId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tS => $composableBuilder(
    column: $table.tS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lon => $composableBuilder(
    column: $table.lon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get altitudeM => $composableBuilder(
    column: $table.altitudeM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get speedMps => $composableBuilder(
    column: $table.speedMps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get heartRate => $composableBuilder(
    column: $table.heartRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get uploaded => $composableBuilder(
    column: $table.uploaded,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RideSamplesTableOrderingComposer
    extends Composer<_$AppDatabase, $RideSamplesTable> {
  $$RideSamplesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get rideId => $composableBuilder(
    column: $table.rideId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tS => $composableBuilder(
    column: $table.tS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lon => $composableBuilder(
    column: $table.lon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get altitudeM => $composableBuilder(
    column: $table.altitudeM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get speedMps => $composableBuilder(
    column: $table.speedMps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get heartRate => $composableBuilder(
    column: $table.heartRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get uploaded => $composableBuilder(
    column: $table.uploaded,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RideSamplesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RideSamplesTable> {
  $$RideSamplesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get rideId =>
      $composableBuilder(column: $table.rideId, builder: (column) => column);

  GeneratedColumn<int> get tS =>
      $composableBuilder(column: $table.tS, builder: (column) => column);

  GeneratedColumn<double> get lat =>
      $composableBuilder(column: $table.lat, builder: (column) => column);

  GeneratedColumn<double> get lon =>
      $composableBuilder(column: $table.lon, builder: (column) => column);

  GeneratedColumn<double> get altitudeM =>
      $composableBuilder(column: $table.altitudeM, builder: (column) => column);

  GeneratedColumn<double> get speedMps =>
      $composableBuilder(column: $table.speedMps, builder: (column) => column);

  GeneratedColumn<int> get heartRate =>
      $composableBuilder(column: $table.heartRate, builder: (column) => column);

  GeneratedColumn<bool> get uploaded =>
      $composableBuilder(column: $table.uploaded, builder: (column) => column);
}

class $$RideSamplesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RideSamplesTable,
          RideSampleRow,
          $$RideSamplesTableFilterComposer,
          $$RideSamplesTableOrderingComposer,
          $$RideSamplesTableAnnotationComposer,
          $$RideSamplesTableCreateCompanionBuilder,
          $$RideSamplesTableUpdateCompanionBuilder,
          (
            RideSampleRow,
            BaseReferences<_$AppDatabase, $RideSamplesTable, RideSampleRow>,
          ),
          RideSampleRow,
          PrefetchHooks Function()
        > {
  $$RideSamplesTableTableManager(_$AppDatabase db, $RideSamplesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RideSamplesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RideSamplesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RideSamplesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> rideId = const Value.absent(),
                Value<int> tS = const Value.absent(),
                Value<double> lat = const Value.absent(),
                Value<double> lon = const Value.absent(),
                Value<double?> altitudeM = const Value.absent(),
                Value<double?> speedMps = const Value.absent(),
                Value<int?> heartRate = const Value.absent(),
                Value<bool> uploaded = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RideSamplesCompanion(
                rideId: rideId,
                tS: tS,
                lat: lat,
                lon: lon,
                altitudeM: altitudeM,
                speedMps: speedMps,
                heartRate: heartRate,
                uploaded: uploaded,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String rideId,
                required int tS,
                required double lat,
                required double lon,
                Value<double?> altitudeM = const Value.absent(),
                Value<double?> speedMps = const Value.absent(),
                Value<int?> heartRate = const Value.absent(),
                Value<bool> uploaded = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RideSamplesCompanion.insert(
                rideId: rideId,
                tS: tS,
                lat: lat,
                lon: lon,
                altitudeM: altitudeM,
                speedMps: speedMps,
                heartRate: heartRate,
                uploaded: uploaded,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RideSamplesTable, RideSampleRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $RideSamplesTable,
                    RideSampleRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RideSamplesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RideSamplesTable,
      RideSampleRow,
      $$RideSamplesTableFilterComposer,
      $$RideSamplesTableOrderingComposer,
      $$RideSamplesTableAnnotationComposer,
      $$RideSamplesTableCreateCompanionBuilder,
      $$RideSamplesTableUpdateCompanionBuilder,
      (
        RideSampleRow,
        BaseReferences<_$AppDatabase, $RideSamplesTable, RideSampleRow>,
      ),
      RideSampleRow,
      PrefetchHooks Function()
    >;
typedef $$SettingsTableCreateCompanionBuilder = SettingsCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$SettingsTableUpdateCompanionBuilder = SettingsCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$SettingsTableFilterComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SettingsTable,
          SettingRow,
          $$SettingsTableFilterComposer,
          $$SettingsTableOrderingComposer,
          $$SettingsTableAnnotationComposer,
          $$SettingsTableCreateCompanionBuilder,
          $$SettingsTableUpdateCompanionBuilder,
          (
            SettingRow,
            BaseReferences<_$AppDatabase, $SettingsTable, SettingRow>,
          ),
          SettingRow,
          PrefetchHooks Function()
        > {
  $$SettingsTableTableManager(_$AppDatabase db, $SettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => SettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => SettingsCompanion.insert(key: key, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettingsTable, SettingRow>(table),
                  BaseReferences<_$AppDatabase, $SettingsTable, SettingRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SettingsTable,
      SettingRow,
      $$SettingsTableFilterComposer,
      $$SettingsTableOrderingComposer,
      $$SettingsTableAnnotationComposer,
      $$SettingsTableCreateCompanionBuilder,
      $$SettingsTableUpdateCompanionBuilder,
      (SettingRow, BaseReferences<_$AppDatabase, $SettingsTable, SettingRow>),
      SettingRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ProfilesTableTableManager get profiles =>
      $$ProfilesTableTableManager(_db, _db.profiles);
  $$SweatTestsTableTableManager get sweatTests =>
      $$SweatTestsTableTableManager(_db, _db.sweatTests);
  $$FoodsTableTableManager get foods =>
      $$FoodsTableTableManager(_db, _db.foods);
  $$RidePlansTableTableManager get ridePlans =>
      $$RidePlansTableTableManager(_db, _db.ridePlans);
  $$PlanItemsTableTableManager get planItems =>
      $$PlanItemsTableTableManager(_db, _db.planItems);
  $$RidesTableTableManager get rides =>
      $$RidesTableTableManager(_db, _db.rides);
  $$CuesTableTableManager get cues => $$CuesTableTableManager(_db, _db.cues);
  $$IntakeLogsTableTableManager get intakeLogs =>
      $$IntakeLogsTableTableManager(_db, _db.intakeLogs);
  $$WeightLogsTableTableManager get weightLogs =>
      $$WeightLogsTableTableManager(_db, _db.weightLogs);
  $$RideSamplesTableTableManager get rideSamples =>
      $$RideSamplesTableTableManager(_db, _db.rideSamples);
  $$SettingsTableTableManager get settings =>
      $$SettingsTableTableManager(_db, _db.settings);
}
