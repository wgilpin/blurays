// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $CatalogueEntriesTable extends CatalogueEntries
    with TableInfo<$CatalogueEntriesTable, CatalogueEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CatalogueEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    clientDefault: () => const Uuid().v4(),
  );
  static const VerificationMeta _tmdbIdMeta = const VerificationMeta('tmdbId');
  @override
  late final GeneratedColumn<int> tmdbId = GeneratedColumn<int>(
    'tmdb_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _canonicalTitleMeta = const VerificationMeta(
    'canonicalTitle',
  );
  @override
  late final GeneratedColumn<String> canonicalTitle = GeneratedColumn<String>(
    'canonical_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _releaseYearMeta = const VerificationMeta(
    'releaseYear',
  );
  @override
  late final GeneratedColumn<int> releaseYear = GeneratedColumn<int>(
    'release_year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _formatMeta = const VerificationMeta('format');
  @override
  late final GeneratedColumn<String> format = GeneratedColumn<String>(
    'format',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceConfidenceMeta = const VerificationMeta(
    'sourceConfidence',
  );
  @override
  late final GeneratedColumn<String> sourceConfidence = GeneratedColumn<String>(
    'source_confidence',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    tmdbId,
    canonicalTitle,
    releaseYear,
    format,
    sourceConfidence,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'catalogue_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<CatalogueEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('tmdb_id')) {
      context.handle(
        _tmdbIdMeta,
        tmdbId.isAcceptableOrUnknown(data['tmdb_id']!, _tmdbIdMeta),
      );
    }
    if (data.containsKey('canonical_title')) {
      context.handle(
        _canonicalTitleMeta,
        canonicalTitle.isAcceptableOrUnknown(
          data['canonical_title']!,
          _canonicalTitleMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_canonicalTitleMeta);
    }
    if (data.containsKey('release_year')) {
      context.handle(
        _releaseYearMeta,
        releaseYear.isAcceptableOrUnknown(
          data['release_year']!,
          _releaseYearMeta,
        ),
      );
    }
    if (data.containsKey('format')) {
      context.handle(
        _formatMeta,
        format.isAcceptableOrUnknown(data['format']!, _formatMeta),
      );
    } else if (isInserting) {
      context.missing(_formatMeta);
    }
    if (data.containsKey('source_confidence')) {
      context.handle(
        _sourceConfidenceMeta,
        sourceConfidence.isAcceptableOrUnknown(
          data['source_confidence']!,
          _sourceConfidenceMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sourceConfidenceMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CatalogueEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CatalogueEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      tmdbId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tmdb_id'],
      ),
      canonicalTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}canonical_title'],
      )!,
      releaseYear: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}release_year'],
      ),
      format: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}format'],
      )!,
      sourceConfidence: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_confidence'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $CatalogueEntriesTable createAlias(String alias) {
    return $CatalogueEntriesTable(attachedDatabase, alias);
  }
}

class CatalogueEntry extends DataClass implements Insertable<CatalogueEntry> {
  final String id;
  final int? tmdbId;
  final String canonicalTitle;
  final int? releaseYear;
  final String format;
  final String sourceConfidence;
  final DateTime createdAt;
  const CatalogueEntry({
    required this.id,
    this.tmdbId,
    required this.canonicalTitle,
    this.releaseYear,
    required this.format,
    required this.sourceConfidence,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || tmdbId != null) {
      map['tmdb_id'] = Variable<int>(tmdbId);
    }
    map['canonical_title'] = Variable<String>(canonicalTitle);
    if (!nullToAbsent || releaseYear != null) {
      map['release_year'] = Variable<int>(releaseYear);
    }
    map['format'] = Variable<String>(format);
    map['source_confidence'] = Variable<String>(sourceConfidence);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  CatalogueEntriesCompanion toCompanion(bool nullToAbsent) {
    return CatalogueEntriesCompanion(
      id: Value(id),
      tmdbId: tmdbId == null && nullToAbsent
          ? const Value.absent()
          : Value(tmdbId),
      canonicalTitle: Value(canonicalTitle),
      releaseYear: releaseYear == null && nullToAbsent
          ? const Value.absent()
          : Value(releaseYear),
      format: Value(format),
      sourceConfidence: Value(sourceConfidence),
      createdAt: Value(createdAt),
    );
  }

  factory CatalogueEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CatalogueEntry(
      id: serializer.fromJson<String>(json['id']),
      tmdbId: serializer.fromJson<int?>(json['tmdbId']),
      canonicalTitle: serializer.fromJson<String>(json['canonicalTitle']),
      releaseYear: serializer.fromJson<int?>(json['releaseYear']),
      format: serializer.fromJson<String>(json['format']),
      sourceConfidence: serializer.fromJson<String>(json['sourceConfidence']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'tmdbId': serializer.toJson<int?>(tmdbId),
      'canonicalTitle': serializer.toJson<String>(canonicalTitle),
      'releaseYear': serializer.toJson<int?>(releaseYear),
      'format': serializer.toJson<String>(format),
      'sourceConfidence': serializer.toJson<String>(sourceConfidence),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  CatalogueEntry copyWith({
    String? id,
    Value<int?> tmdbId = const Value.absent(),
    String? canonicalTitle,
    Value<int?> releaseYear = const Value.absent(),
    String? format,
    String? sourceConfidence,
    DateTime? createdAt,
  }) => CatalogueEntry(
    id: id ?? this.id,
    tmdbId: tmdbId.present ? tmdbId.value : this.tmdbId,
    canonicalTitle: canonicalTitle ?? this.canonicalTitle,
    releaseYear: releaseYear.present ? releaseYear.value : this.releaseYear,
    format: format ?? this.format,
    sourceConfidence: sourceConfidence ?? this.sourceConfidence,
    createdAt: createdAt ?? this.createdAt,
  );
  CatalogueEntry copyWithCompanion(CatalogueEntriesCompanion data) {
    return CatalogueEntry(
      id: data.id.present ? data.id.value : this.id,
      tmdbId: data.tmdbId.present ? data.tmdbId.value : this.tmdbId,
      canonicalTitle: data.canonicalTitle.present
          ? data.canonicalTitle.value
          : this.canonicalTitle,
      releaseYear: data.releaseYear.present
          ? data.releaseYear.value
          : this.releaseYear,
      format: data.format.present ? data.format.value : this.format,
      sourceConfidence: data.sourceConfidence.present
          ? data.sourceConfidence.value
          : this.sourceConfidence,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CatalogueEntry(')
          ..write('id: $id, ')
          ..write('tmdbId: $tmdbId, ')
          ..write('canonicalTitle: $canonicalTitle, ')
          ..write('releaseYear: $releaseYear, ')
          ..write('format: $format, ')
          ..write('sourceConfidence: $sourceConfidence, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    tmdbId,
    canonicalTitle,
    releaseYear,
    format,
    sourceConfidence,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CatalogueEntry &&
          other.id == this.id &&
          other.tmdbId == this.tmdbId &&
          other.canonicalTitle == this.canonicalTitle &&
          other.releaseYear == this.releaseYear &&
          other.format == this.format &&
          other.sourceConfidence == this.sourceConfidence &&
          other.createdAt == this.createdAt);
}

class CatalogueEntriesCompanion extends UpdateCompanion<CatalogueEntry> {
  final Value<String> id;
  final Value<int?> tmdbId;
  final Value<String> canonicalTitle;
  final Value<int?> releaseYear;
  final Value<String> format;
  final Value<String> sourceConfidence;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const CatalogueEntriesCompanion({
    this.id = const Value.absent(),
    this.tmdbId = const Value.absent(),
    this.canonicalTitle = const Value.absent(),
    this.releaseYear = const Value.absent(),
    this.format = const Value.absent(),
    this.sourceConfidence = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CatalogueEntriesCompanion.insert({
    this.id = const Value.absent(),
    this.tmdbId = const Value.absent(),
    required String canonicalTitle,
    this.releaseYear = const Value.absent(),
    required String format,
    required String sourceConfidence,
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : canonicalTitle = Value(canonicalTitle),
       format = Value(format),
       sourceConfidence = Value(sourceConfidence);
  static Insertable<CatalogueEntry> custom({
    Expression<String>? id,
    Expression<int>? tmdbId,
    Expression<String>? canonicalTitle,
    Expression<int>? releaseYear,
    Expression<String>? format,
    Expression<String>? sourceConfidence,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (tmdbId != null) 'tmdb_id': tmdbId,
      if (canonicalTitle != null) 'canonical_title': canonicalTitle,
      if (releaseYear != null) 'release_year': releaseYear,
      if (format != null) 'format': format,
      if (sourceConfidence != null) 'source_confidence': sourceConfidence,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CatalogueEntriesCompanion copyWith({
    Value<String>? id,
    Value<int?>? tmdbId,
    Value<String>? canonicalTitle,
    Value<int?>? releaseYear,
    Value<String>? format,
    Value<String>? sourceConfidence,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return CatalogueEntriesCompanion(
      id: id ?? this.id,
      tmdbId: tmdbId ?? this.tmdbId,
      canonicalTitle: canonicalTitle ?? this.canonicalTitle,
      releaseYear: releaseYear ?? this.releaseYear,
      format: format ?? this.format,
      sourceConfidence: sourceConfidence ?? this.sourceConfidence,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (tmdbId.present) {
      map['tmdb_id'] = Variable<int>(tmdbId.value);
    }
    if (canonicalTitle.present) {
      map['canonical_title'] = Variable<String>(canonicalTitle.value);
    }
    if (releaseYear.present) {
      map['release_year'] = Variable<int>(releaseYear.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(format.value);
    }
    if (sourceConfidence.present) {
      map['source_confidence'] = Variable<String>(sourceConfidence.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CatalogueEntriesCompanion(')
          ..write('id: $id, ')
          ..write('tmdbId: $tmdbId, ')
          ..write('canonicalTitle: $canonicalTitle, ')
          ..write('releaseYear: $releaseYear, ')
          ..write('format: $format, ')
          ..write('sourceConfidence: $sourceConfidence, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WantedEntriesTable extends WantedEntries
    with TableInfo<$WantedEntriesTable, WantedEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WantedEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    clientDefault: () => const Uuid().v4(),
  );
  static const VerificationMeta _tmdbIdMeta = const VerificationMeta('tmdbId');
  @override
  late final GeneratedColumn<int> tmdbId = GeneratedColumn<int>(
    'tmdb_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _canonicalTitleMeta = const VerificationMeta(
    'canonicalTitle',
  );
  @override
  late final GeneratedColumn<String> canonicalTitle = GeneratedColumn<String>(
    'canonical_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _releaseYearMeta = const VerificationMeta(
    'releaseYear',
  );
  @override
  late final GeneratedColumn<int> releaseYear = GeneratedColumn<int>(
    'release_year',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _formatMeta = const VerificationMeta('format');
  @override
  late final GeneratedColumn<String> format = GeneratedColumn<String>(
    'format',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    tmdbId,
    canonicalTitle,
    releaseYear,
    format,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'wanted_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<WantedEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('tmdb_id')) {
      context.handle(
        _tmdbIdMeta,
        tmdbId.isAcceptableOrUnknown(data['tmdb_id']!, _tmdbIdMeta),
      );
    } else if (isInserting) {
      context.missing(_tmdbIdMeta);
    }
    if (data.containsKey('canonical_title')) {
      context.handle(
        _canonicalTitleMeta,
        canonicalTitle.isAcceptableOrUnknown(
          data['canonical_title']!,
          _canonicalTitleMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_canonicalTitleMeta);
    }
    if (data.containsKey('release_year')) {
      context.handle(
        _releaseYearMeta,
        releaseYear.isAcceptableOrUnknown(
          data['release_year']!,
          _releaseYearMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_releaseYearMeta);
    }
    if (data.containsKey('format')) {
      context.handle(
        _formatMeta,
        format.isAcceptableOrUnknown(data['format']!, _formatMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WantedEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WantedEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      tmdbId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tmdb_id'],
      )!,
      canonicalTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}canonical_title'],
      )!,
      releaseYear: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}release_year'],
      )!,
      format: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}format'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $WantedEntriesTable createAlias(String alias) {
    return $WantedEntriesTable(attachedDatabase, alias);
  }
}

class WantedEntry extends DataClass implements Insertable<WantedEntry> {
  final String id;
  final int tmdbId;
  final String canonicalTitle;
  final int releaseYear;
  final String? format;
  final DateTime createdAt;
  const WantedEntry({
    required this.id,
    required this.tmdbId,
    required this.canonicalTitle,
    required this.releaseYear,
    this.format,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['tmdb_id'] = Variable<int>(tmdbId);
    map['canonical_title'] = Variable<String>(canonicalTitle);
    map['release_year'] = Variable<int>(releaseYear);
    if (!nullToAbsent || format != null) {
      map['format'] = Variable<String>(format);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  WantedEntriesCompanion toCompanion(bool nullToAbsent) {
    return WantedEntriesCompanion(
      id: Value(id),
      tmdbId: Value(tmdbId),
      canonicalTitle: Value(canonicalTitle),
      releaseYear: Value(releaseYear),
      format: format == null && nullToAbsent
          ? const Value.absent()
          : Value(format),
      createdAt: Value(createdAt),
    );
  }

  factory WantedEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WantedEntry(
      id: serializer.fromJson<String>(json['id']),
      tmdbId: serializer.fromJson<int>(json['tmdbId']),
      canonicalTitle: serializer.fromJson<String>(json['canonicalTitle']),
      releaseYear: serializer.fromJson<int>(json['releaseYear']),
      format: serializer.fromJson<String?>(json['format']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'tmdbId': serializer.toJson<int>(tmdbId),
      'canonicalTitle': serializer.toJson<String>(canonicalTitle),
      'releaseYear': serializer.toJson<int>(releaseYear),
      'format': serializer.toJson<String?>(format),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  WantedEntry copyWith({
    String? id,
    int? tmdbId,
    String? canonicalTitle,
    int? releaseYear,
    Value<String?> format = const Value.absent(),
    DateTime? createdAt,
  }) => WantedEntry(
    id: id ?? this.id,
    tmdbId: tmdbId ?? this.tmdbId,
    canonicalTitle: canonicalTitle ?? this.canonicalTitle,
    releaseYear: releaseYear ?? this.releaseYear,
    format: format.present ? format.value : this.format,
    createdAt: createdAt ?? this.createdAt,
  );
  WantedEntry copyWithCompanion(WantedEntriesCompanion data) {
    return WantedEntry(
      id: data.id.present ? data.id.value : this.id,
      tmdbId: data.tmdbId.present ? data.tmdbId.value : this.tmdbId,
      canonicalTitle: data.canonicalTitle.present
          ? data.canonicalTitle.value
          : this.canonicalTitle,
      releaseYear: data.releaseYear.present
          ? data.releaseYear.value
          : this.releaseYear,
      format: data.format.present ? data.format.value : this.format,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WantedEntry(')
          ..write('id: $id, ')
          ..write('tmdbId: $tmdbId, ')
          ..write('canonicalTitle: $canonicalTitle, ')
          ..write('releaseYear: $releaseYear, ')
          ..write('format: $format, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, tmdbId, canonicalTitle, releaseYear, format, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WantedEntry &&
          other.id == this.id &&
          other.tmdbId == this.tmdbId &&
          other.canonicalTitle == this.canonicalTitle &&
          other.releaseYear == this.releaseYear &&
          other.format == this.format &&
          other.createdAt == this.createdAt);
}

class WantedEntriesCompanion extends UpdateCompanion<WantedEntry> {
  final Value<String> id;
  final Value<int> tmdbId;
  final Value<String> canonicalTitle;
  final Value<int> releaseYear;
  final Value<String?> format;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const WantedEntriesCompanion({
    this.id = const Value.absent(),
    this.tmdbId = const Value.absent(),
    this.canonicalTitle = const Value.absent(),
    this.releaseYear = const Value.absent(),
    this.format = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WantedEntriesCompanion.insert({
    this.id = const Value.absent(),
    required int tmdbId,
    required String canonicalTitle,
    required int releaseYear,
    this.format = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : tmdbId = Value(tmdbId),
       canonicalTitle = Value(canonicalTitle),
       releaseYear = Value(releaseYear);
  static Insertable<WantedEntry> custom({
    Expression<String>? id,
    Expression<int>? tmdbId,
    Expression<String>? canonicalTitle,
    Expression<int>? releaseYear,
    Expression<String>? format,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (tmdbId != null) 'tmdb_id': tmdbId,
      if (canonicalTitle != null) 'canonical_title': canonicalTitle,
      if (releaseYear != null) 'release_year': releaseYear,
      if (format != null) 'format': format,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WantedEntriesCompanion copyWith({
    Value<String>? id,
    Value<int>? tmdbId,
    Value<String>? canonicalTitle,
    Value<int>? releaseYear,
    Value<String?>? format,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return WantedEntriesCompanion(
      id: id ?? this.id,
      tmdbId: tmdbId ?? this.tmdbId,
      canonicalTitle: canonicalTitle ?? this.canonicalTitle,
      releaseYear: releaseYear ?? this.releaseYear,
      format: format ?? this.format,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (tmdbId.present) {
      map['tmdb_id'] = Variable<int>(tmdbId.value);
    }
    if (canonicalTitle.present) {
      map['canonical_title'] = Variable<String>(canonicalTitle.value);
    }
    if (releaseYear.present) {
      map['release_year'] = Variable<int>(releaseYear.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(format.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WantedEntriesCompanion(')
          ..write('id: $id, ')
          ..write('tmdbId: $tmdbId, ')
          ..write('canonicalTitle: $canonicalTitle, ')
          ..write('releaseYear: $releaseYear, ')
          ..write('format: $format, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecognitionAuditLogsTable extends RecognitionAuditLogs
    with TableInfo<$RecognitionAuditLogsTable, RecognitionAuditLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecognitionAuditLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    clientDefault: () => const Uuid().v4(),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _purposeMeta = const VerificationMeta(
    'purpose',
  );
  @override
  late final GeneratedColumn<String> purpose = GeneratedColumn<String>(
    'purpose',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _photoBytesSizeMeta = const VerificationMeta(
    'photoBytesSize',
  );
  @override
  late final GeneratedColumn<int> photoBytesSize = GeneratedColumn<int>(
    'photo_bytes_size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modelNameMeta = const VerificationMeta(
    'modelName',
  );
  @override
  late final GeneratedColumn<String> modelName = GeneratedColumn<String>(
    'model_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _geminiStatusMeta = const VerificationMeta(
    'geminiStatus',
  );
  @override
  late final GeneratedColumn<String> geminiStatus = GeneratedColumn<String>(
    'gemini_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _spinesReturnedMeta = const VerificationMeta(
    'spinesReturned',
  );
  @override
  late final GeneratedColumn<int> spinesReturned = GeneratedColumn<int>(
    'spines_returned',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tmdbLookupsMeta = const VerificationMeta(
    'tmdbLookups',
  );
  @override
  late final GeneratedColumn<int> tmdbLookups = GeneratedColumn<int>(
    'tmdb_lookups',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    purpose,
    photoBytesSize,
    modelName,
    geminiStatus,
    spinesReturned,
    tmdbLookups,
    durationMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recognition_audit_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecognitionAuditLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('purpose')) {
      context.handle(
        _purposeMeta,
        purpose.isAcceptableOrUnknown(data['purpose']!, _purposeMeta),
      );
    } else if (isInserting) {
      context.missing(_purposeMeta);
    }
    if (data.containsKey('photo_bytes_size')) {
      context.handle(
        _photoBytesSizeMeta,
        photoBytesSize.isAcceptableOrUnknown(
          data['photo_bytes_size']!,
          _photoBytesSizeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_photoBytesSizeMeta);
    }
    if (data.containsKey('model_name')) {
      context.handle(
        _modelNameMeta,
        modelName.isAcceptableOrUnknown(data['model_name']!, _modelNameMeta),
      );
    } else if (isInserting) {
      context.missing(_modelNameMeta);
    }
    if (data.containsKey('gemini_status')) {
      context.handle(
        _geminiStatusMeta,
        geminiStatus.isAcceptableOrUnknown(
          data['gemini_status']!,
          _geminiStatusMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_geminiStatusMeta);
    }
    if (data.containsKey('spines_returned')) {
      context.handle(
        _spinesReturnedMeta,
        spinesReturned.isAcceptableOrUnknown(
          data['spines_returned']!,
          _spinesReturnedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_spinesReturnedMeta);
    }
    if (data.containsKey('tmdb_lookups')) {
      context.handle(
        _tmdbLookupsMeta,
        tmdbLookups.isAcceptableOrUnknown(
          data['tmdb_lookups']!,
          _tmdbLookupsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_tmdbLookupsMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecognitionAuditLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecognitionAuditLog(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      purpose: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}purpose'],
      )!,
      photoBytesSize: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}photo_bytes_size'],
      )!,
      modelName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model_name'],
      )!,
      geminiStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gemini_status'],
      )!,
      spinesReturned: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}spines_returned'],
      )!,
      tmdbLookups: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tmdb_lookups'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
    );
  }

  @override
  $RecognitionAuditLogsTable createAlias(String alias) {
    return $RecognitionAuditLogsTable(attachedDatabase, alias);
  }
}

class RecognitionAuditLog extends DataClass
    implements Insertable<RecognitionAuditLog> {
  final String id;
  final DateTime createdAt;
  final String purpose;
  final int photoBytesSize;
  final String modelName;
  final String geminiStatus;
  final int spinesReturned;
  final int tmdbLookups;
  final int durationMs;
  const RecognitionAuditLog({
    required this.id,
    required this.createdAt,
    required this.purpose,
    required this.photoBytesSize,
    required this.modelName,
    required this.geminiStatus,
    required this.spinesReturned,
    required this.tmdbLookups,
    required this.durationMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['purpose'] = Variable<String>(purpose);
    map['photo_bytes_size'] = Variable<int>(photoBytesSize);
    map['model_name'] = Variable<String>(modelName);
    map['gemini_status'] = Variable<String>(geminiStatus);
    map['spines_returned'] = Variable<int>(spinesReturned);
    map['tmdb_lookups'] = Variable<int>(tmdbLookups);
    map['duration_ms'] = Variable<int>(durationMs);
    return map;
  }

  RecognitionAuditLogsCompanion toCompanion(bool nullToAbsent) {
    return RecognitionAuditLogsCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      purpose: Value(purpose),
      photoBytesSize: Value(photoBytesSize),
      modelName: Value(modelName),
      geminiStatus: Value(geminiStatus),
      spinesReturned: Value(spinesReturned),
      tmdbLookups: Value(tmdbLookups),
      durationMs: Value(durationMs),
    );
  }

  factory RecognitionAuditLog.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecognitionAuditLog(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      purpose: serializer.fromJson<String>(json['purpose']),
      photoBytesSize: serializer.fromJson<int>(json['photoBytesSize']),
      modelName: serializer.fromJson<String>(json['modelName']),
      geminiStatus: serializer.fromJson<String>(json['geminiStatus']),
      spinesReturned: serializer.fromJson<int>(json['spinesReturned']),
      tmdbLookups: serializer.fromJson<int>(json['tmdbLookups']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'purpose': serializer.toJson<String>(purpose),
      'photoBytesSize': serializer.toJson<int>(photoBytesSize),
      'modelName': serializer.toJson<String>(modelName),
      'geminiStatus': serializer.toJson<String>(geminiStatus),
      'spinesReturned': serializer.toJson<int>(spinesReturned),
      'tmdbLookups': serializer.toJson<int>(tmdbLookups),
      'durationMs': serializer.toJson<int>(durationMs),
    };
  }

  RecognitionAuditLog copyWith({
    String? id,
    DateTime? createdAt,
    String? purpose,
    int? photoBytesSize,
    String? modelName,
    String? geminiStatus,
    int? spinesReturned,
    int? tmdbLookups,
    int? durationMs,
  }) => RecognitionAuditLog(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    purpose: purpose ?? this.purpose,
    photoBytesSize: photoBytesSize ?? this.photoBytesSize,
    modelName: modelName ?? this.modelName,
    geminiStatus: geminiStatus ?? this.geminiStatus,
    spinesReturned: spinesReturned ?? this.spinesReturned,
    tmdbLookups: tmdbLookups ?? this.tmdbLookups,
    durationMs: durationMs ?? this.durationMs,
  );
  RecognitionAuditLog copyWithCompanion(RecognitionAuditLogsCompanion data) {
    return RecognitionAuditLog(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      purpose: data.purpose.present ? data.purpose.value : this.purpose,
      photoBytesSize: data.photoBytesSize.present
          ? data.photoBytesSize.value
          : this.photoBytesSize,
      modelName: data.modelName.present ? data.modelName.value : this.modelName,
      geminiStatus: data.geminiStatus.present
          ? data.geminiStatus.value
          : this.geminiStatus,
      spinesReturned: data.spinesReturned.present
          ? data.spinesReturned.value
          : this.spinesReturned,
      tmdbLookups: data.tmdbLookups.present
          ? data.tmdbLookups.value
          : this.tmdbLookups,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecognitionAuditLog(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('purpose: $purpose, ')
          ..write('photoBytesSize: $photoBytesSize, ')
          ..write('modelName: $modelName, ')
          ..write('geminiStatus: $geminiStatus, ')
          ..write('spinesReturned: $spinesReturned, ')
          ..write('tmdbLookups: $tmdbLookups, ')
          ..write('durationMs: $durationMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    purpose,
    photoBytesSize,
    modelName,
    geminiStatus,
    spinesReturned,
    tmdbLookups,
    durationMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecognitionAuditLog &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.purpose == this.purpose &&
          other.photoBytesSize == this.photoBytesSize &&
          other.modelName == this.modelName &&
          other.geminiStatus == this.geminiStatus &&
          other.spinesReturned == this.spinesReturned &&
          other.tmdbLookups == this.tmdbLookups &&
          other.durationMs == this.durationMs);
}

class RecognitionAuditLogsCompanion
    extends UpdateCompanion<RecognitionAuditLog> {
  final Value<String> id;
  final Value<DateTime> createdAt;
  final Value<String> purpose;
  final Value<int> photoBytesSize;
  final Value<String> modelName;
  final Value<String> geminiStatus;
  final Value<int> spinesReturned;
  final Value<int> tmdbLookups;
  final Value<int> durationMs;
  final Value<int> rowid;
  const RecognitionAuditLogsCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.purpose = const Value.absent(),
    this.photoBytesSize = const Value.absent(),
    this.modelName = const Value.absent(),
    this.geminiStatus = const Value.absent(),
    this.spinesReturned = const Value.absent(),
    this.tmdbLookups = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecognitionAuditLogsCompanion.insert({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    required String purpose,
    required int photoBytesSize,
    required String modelName,
    required String geminiStatus,
    required int spinesReturned,
    required int tmdbLookups,
    required int durationMs,
    this.rowid = const Value.absent(),
  }) : purpose = Value(purpose),
       photoBytesSize = Value(photoBytesSize),
       modelName = Value(modelName),
       geminiStatus = Value(geminiStatus),
       spinesReturned = Value(spinesReturned),
       tmdbLookups = Value(tmdbLookups),
       durationMs = Value(durationMs);
  static Insertable<RecognitionAuditLog> custom({
    Expression<String>? id,
    Expression<DateTime>? createdAt,
    Expression<String>? purpose,
    Expression<int>? photoBytesSize,
    Expression<String>? modelName,
    Expression<String>? geminiStatus,
    Expression<int>? spinesReturned,
    Expression<int>? tmdbLookups,
    Expression<int>? durationMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (purpose != null) 'purpose': purpose,
      if (photoBytesSize != null) 'photo_bytes_size': photoBytesSize,
      if (modelName != null) 'model_name': modelName,
      if (geminiStatus != null) 'gemini_status': geminiStatus,
      if (spinesReturned != null) 'spines_returned': spinesReturned,
      if (tmdbLookups != null) 'tmdb_lookups': tmdbLookups,
      if (durationMs != null) 'duration_ms': durationMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecognitionAuditLogsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? createdAt,
    Value<String>? purpose,
    Value<int>? photoBytesSize,
    Value<String>? modelName,
    Value<String>? geminiStatus,
    Value<int>? spinesReturned,
    Value<int>? tmdbLookups,
    Value<int>? durationMs,
    Value<int>? rowid,
  }) {
    return RecognitionAuditLogsCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      purpose: purpose ?? this.purpose,
      photoBytesSize: photoBytesSize ?? this.photoBytesSize,
      modelName: modelName ?? this.modelName,
      geminiStatus: geminiStatus ?? this.geminiStatus,
      spinesReturned: spinesReturned ?? this.spinesReturned,
      tmdbLookups: tmdbLookups ?? this.tmdbLookups,
      durationMs: durationMs ?? this.durationMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (purpose.present) {
      map['purpose'] = Variable<String>(purpose.value);
    }
    if (photoBytesSize.present) {
      map['photo_bytes_size'] = Variable<int>(photoBytesSize.value);
    }
    if (modelName.present) {
      map['model_name'] = Variable<String>(modelName.value);
    }
    if (geminiStatus.present) {
      map['gemini_status'] = Variable<String>(geminiStatus.value);
    }
    if (spinesReturned.present) {
      map['spines_returned'] = Variable<int>(spinesReturned.value);
    }
    if (tmdbLookups.present) {
      map['tmdb_lookups'] = Variable<int>(tmdbLookups.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecognitionAuditLogsCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('purpose: $purpose, ')
          ..write('photoBytesSize: $photoBytesSize, ')
          ..write('modelName: $modelName, ')
          ..write('geminiStatus: $geminiStatus, ')
          ..write('spinesReturned: $spinesReturned, ')
          ..write('tmdbLookups: $tmdbLookups, ')
          ..write('durationMs: $durationMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $CatalogueEntriesTable catalogueEntries = $CatalogueEntriesTable(
    this,
  );
  late final $WantedEntriesTable wantedEntries = $WantedEntriesTable(this);
  late final $RecognitionAuditLogsTable recognitionAuditLogs =
      $RecognitionAuditLogsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    catalogueEntries,
    wantedEntries,
    recognitionAuditLogs,
  ];
}

typedef $$CatalogueEntriesTableCreateCompanionBuilder =
    CatalogueEntriesCompanion Function({
      Value<String> id,
      Value<int?> tmdbId,
      required String canonicalTitle,
      Value<int?> releaseYear,
      required String format,
      required String sourceConfidence,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });
typedef $$CatalogueEntriesTableUpdateCompanionBuilder =
    CatalogueEntriesCompanion Function({
      Value<String> id,
      Value<int?> tmdbId,
      Value<String> canonicalTitle,
      Value<int?> releaseYear,
      Value<String> format,
      Value<String> sourceConfidence,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$CatalogueEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $CatalogueEntriesTable> {
  $$CatalogueEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tmdbId => $composableBuilder(
    column: $table.tmdbId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get canonicalTitle => $composableBuilder(
    column: $table.canonicalTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get releaseYear => $composableBuilder(
    column: $table.releaseYear,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceConfidence => $composableBuilder(
    column: $table.sourceConfidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CatalogueEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $CatalogueEntriesTable> {
  $$CatalogueEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tmdbId => $composableBuilder(
    column: $table.tmdbId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get canonicalTitle => $composableBuilder(
    column: $table.canonicalTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get releaseYear => $composableBuilder(
    column: $table.releaseYear,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceConfidence => $composableBuilder(
    column: $table.sourceConfidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CatalogueEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CatalogueEntriesTable> {
  $$CatalogueEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get tmdbId =>
      $composableBuilder(column: $table.tmdbId, builder: (column) => column);

  GeneratedColumn<String> get canonicalTitle => $composableBuilder(
    column: $table.canonicalTitle,
    builder: (column) => column,
  );

  GeneratedColumn<int> get releaseYear => $composableBuilder(
    column: $table.releaseYear,
    builder: (column) => column,
  );

  GeneratedColumn<String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);

  GeneratedColumn<String> get sourceConfidence => $composableBuilder(
    column: $table.sourceConfidence,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$CatalogueEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CatalogueEntriesTable,
          CatalogueEntry,
          $$CatalogueEntriesTableFilterComposer,
          $$CatalogueEntriesTableOrderingComposer,
          $$CatalogueEntriesTableAnnotationComposer,
          $$CatalogueEntriesTableCreateCompanionBuilder,
          $$CatalogueEntriesTableUpdateCompanionBuilder,
          (
            CatalogueEntry,
            BaseReferences<
              _$AppDatabase,
              $CatalogueEntriesTable,
              CatalogueEntry
            >,
          ),
          CatalogueEntry,
          PrefetchHooks Function()
        > {
  $$CatalogueEntriesTableTableManager(
    _$AppDatabase db,
    $CatalogueEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CatalogueEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CatalogueEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CatalogueEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int?> tmdbId = const Value.absent(),
                Value<String> canonicalTitle = const Value.absent(),
                Value<int?> releaseYear = const Value.absent(),
                Value<String> format = const Value.absent(),
                Value<String> sourceConfidence = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CatalogueEntriesCompanion(
                id: id,
                tmdbId: tmdbId,
                canonicalTitle: canonicalTitle,
                releaseYear: releaseYear,
                format: format,
                sourceConfidence: sourceConfidence,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int?> tmdbId = const Value.absent(),
                required String canonicalTitle,
                Value<int?> releaseYear = const Value.absent(),
                required String format,
                required String sourceConfidence,
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CatalogueEntriesCompanion.insert(
                id: id,
                tmdbId: tmdbId,
                canonicalTitle: canonicalTitle,
                releaseYear: releaseYear,
                format: format,
                sourceConfidence: sourceConfidence,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CatalogueEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CatalogueEntriesTable,
      CatalogueEntry,
      $$CatalogueEntriesTableFilterComposer,
      $$CatalogueEntriesTableOrderingComposer,
      $$CatalogueEntriesTableAnnotationComposer,
      $$CatalogueEntriesTableCreateCompanionBuilder,
      $$CatalogueEntriesTableUpdateCompanionBuilder,
      (
        CatalogueEntry,
        BaseReferences<_$AppDatabase, $CatalogueEntriesTable, CatalogueEntry>,
      ),
      CatalogueEntry,
      PrefetchHooks Function()
    >;
typedef $$WantedEntriesTableCreateCompanionBuilder =
    WantedEntriesCompanion Function({
      Value<String> id,
      required int tmdbId,
      required String canonicalTitle,
      required int releaseYear,
      Value<String?> format,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });
typedef $$WantedEntriesTableUpdateCompanionBuilder =
    WantedEntriesCompanion Function({
      Value<String> id,
      Value<int> tmdbId,
      Value<String> canonicalTitle,
      Value<int> releaseYear,
      Value<String?> format,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$WantedEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $WantedEntriesTable> {
  $$WantedEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tmdbId => $composableBuilder(
    column: $table.tmdbId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get canonicalTitle => $composableBuilder(
    column: $table.canonicalTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get releaseYear => $composableBuilder(
    column: $table.releaseYear,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WantedEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $WantedEntriesTable> {
  $$WantedEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tmdbId => $composableBuilder(
    column: $table.tmdbId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get canonicalTitle => $composableBuilder(
    column: $table.canonicalTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get releaseYear => $composableBuilder(
    column: $table.releaseYear,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WantedEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $WantedEntriesTable> {
  $$WantedEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get tmdbId =>
      $composableBuilder(column: $table.tmdbId, builder: (column) => column);

  GeneratedColumn<String> get canonicalTitle => $composableBuilder(
    column: $table.canonicalTitle,
    builder: (column) => column,
  );

  GeneratedColumn<int> get releaseYear => $composableBuilder(
    column: $table.releaseYear,
    builder: (column) => column,
  );

  GeneratedColumn<String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$WantedEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WantedEntriesTable,
          WantedEntry,
          $$WantedEntriesTableFilterComposer,
          $$WantedEntriesTableOrderingComposer,
          $$WantedEntriesTableAnnotationComposer,
          $$WantedEntriesTableCreateCompanionBuilder,
          $$WantedEntriesTableUpdateCompanionBuilder,
          (
            WantedEntry,
            BaseReferences<_$AppDatabase, $WantedEntriesTable, WantedEntry>,
          ),
          WantedEntry,
          PrefetchHooks Function()
        > {
  $$WantedEntriesTableTableManager(_$AppDatabase db, $WantedEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WantedEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WantedEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WantedEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> tmdbId = const Value.absent(),
                Value<String> canonicalTitle = const Value.absent(),
                Value<int> releaseYear = const Value.absent(),
                Value<String?> format = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WantedEntriesCompanion(
                id: id,
                tmdbId: tmdbId,
                canonicalTitle: canonicalTitle,
                releaseYear: releaseYear,
                format: format,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                required int tmdbId,
                required String canonicalTitle,
                required int releaseYear,
                Value<String?> format = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WantedEntriesCompanion.insert(
                id: id,
                tmdbId: tmdbId,
                canonicalTitle: canonicalTitle,
                releaseYear: releaseYear,
                format: format,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WantedEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WantedEntriesTable,
      WantedEntry,
      $$WantedEntriesTableFilterComposer,
      $$WantedEntriesTableOrderingComposer,
      $$WantedEntriesTableAnnotationComposer,
      $$WantedEntriesTableCreateCompanionBuilder,
      $$WantedEntriesTableUpdateCompanionBuilder,
      (
        WantedEntry,
        BaseReferences<_$AppDatabase, $WantedEntriesTable, WantedEntry>,
      ),
      WantedEntry,
      PrefetchHooks Function()
    >;
typedef $$RecognitionAuditLogsTableCreateCompanionBuilder =
    RecognitionAuditLogsCompanion Function({
      Value<String> id,
      Value<DateTime> createdAt,
      required String purpose,
      required int photoBytesSize,
      required String modelName,
      required String geminiStatus,
      required int spinesReturned,
      required int tmdbLookups,
      required int durationMs,
      Value<int> rowid,
    });
typedef $$RecognitionAuditLogsTableUpdateCompanionBuilder =
    RecognitionAuditLogsCompanion Function({
      Value<String> id,
      Value<DateTime> createdAt,
      Value<String> purpose,
      Value<int> photoBytesSize,
      Value<String> modelName,
      Value<String> geminiStatus,
      Value<int> spinesReturned,
      Value<int> tmdbLookups,
      Value<int> durationMs,
      Value<int> rowid,
    });

class $$RecognitionAuditLogsTableFilterComposer
    extends Composer<_$AppDatabase, $RecognitionAuditLogsTable> {
  $$RecognitionAuditLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get purpose => $composableBuilder(
    column: $table.purpose,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get photoBytesSize => $composableBuilder(
    column: $table.photoBytesSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get modelName => $composableBuilder(
    column: $table.modelName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get geminiStatus => $composableBuilder(
    column: $table.geminiStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get spinesReturned => $composableBuilder(
    column: $table.spinesReturned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tmdbLookups => $composableBuilder(
    column: $table.tmdbLookups,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RecognitionAuditLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $RecognitionAuditLogsTable> {
  $$RecognitionAuditLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get purpose => $composableBuilder(
    column: $table.purpose,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get photoBytesSize => $composableBuilder(
    column: $table.photoBytesSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get modelName => $composableBuilder(
    column: $table.modelName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get geminiStatus => $composableBuilder(
    column: $table.geminiStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get spinesReturned => $composableBuilder(
    column: $table.spinesReturned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tmdbLookups => $composableBuilder(
    column: $table.tmdbLookups,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecognitionAuditLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecognitionAuditLogsTable> {
  $$RecognitionAuditLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get purpose =>
      $composableBuilder(column: $table.purpose, builder: (column) => column);

  GeneratedColumn<int> get photoBytesSize => $composableBuilder(
    column: $table.photoBytesSize,
    builder: (column) => column,
  );

  GeneratedColumn<String> get modelName =>
      $composableBuilder(column: $table.modelName, builder: (column) => column);

  GeneratedColumn<String> get geminiStatus => $composableBuilder(
    column: $table.geminiStatus,
    builder: (column) => column,
  );

  GeneratedColumn<int> get spinesReturned => $composableBuilder(
    column: $table.spinesReturned,
    builder: (column) => column,
  );

  GeneratedColumn<int> get tmdbLookups => $composableBuilder(
    column: $table.tmdbLookups,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );
}

class $$RecognitionAuditLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RecognitionAuditLogsTable,
          RecognitionAuditLog,
          $$RecognitionAuditLogsTableFilterComposer,
          $$RecognitionAuditLogsTableOrderingComposer,
          $$RecognitionAuditLogsTableAnnotationComposer,
          $$RecognitionAuditLogsTableCreateCompanionBuilder,
          $$RecognitionAuditLogsTableUpdateCompanionBuilder,
          (
            RecognitionAuditLog,
            BaseReferences<
              _$AppDatabase,
              $RecognitionAuditLogsTable,
              RecognitionAuditLog
            >,
          ),
          RecognitionAuditLog,
          PrefetchHooks Function()
        > {
  $$RecognitionAuditLogsTableTableManager(
    _$AppDatabase db,
    $RecognitionAuditLogsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecognitionAuditLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecognitionAuditLogsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$RecognitionAuditLogsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String> purpose = const Value.absent(),
                Value<int> photoBytesSize = const Value.absent(),
                Value<String> modelName = const Value.absent(),
                Value<String> geminiStatus = const Value.absent(),
                Value<int> spinesReturned = const Value.absent(),
                Value<int> tmdbLookups = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecognitionAuditLogsCompanion(
                id: id,
                createdAt: createdAt,
                purpose: purpose,
                photoBytesSize: photoBytesSize,
                modelName: modelName,
                geminiStatus: geminiStatus,
                spinesReturned: spinesReturned,
                tmdbLookups: tmdbLookups,
                durationMs: durationMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                required String purpose,
                required int photoBytesSize,
                required String modelName,
                required String geminiStatus,
                required int spinesReturned,
                required int tmdbLookups,
                required int durationMs,
                Value<int> rowid = const Value.absent(),
              }) => RecognitionAuditLogsCompanion.insert(
                id: id,
                createdAt: createdAt,
                purpose: purpose,
                photoBytesSize: photoBytesSize,
                modelName: modelName,
                geminiStatus: geminiStatus,
                spinesReturned: spinesReturned,
                tmdbLookups: tmdbLookups,
                durationMs: durationMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecognitionAuditLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RecognitionAuditLogsTable,
      RecognitionAuditLog,
      $$RecognitionAuditLogsTableFilterComposer,
      $$RecognitionAuditLogsTableOrderingComposer,
      $$RecognitionAuditLogsTableAnnotationComposer,
      $$RecognitionAuditLogsTableCreateCompanionBuilder,
      $$RecognitionAuditLogsTableUpdateCompanionBuilder,
      (
        RecognitionAuditLog,
        BaseReferences<
          _$AppDatabase,
          $RecognitionAuditLogsTable,
          RecognitionAuditLog
        >,
      ),
      RecognitionAuditLog,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$CatalogueEntriesTableTableManager get catalogueEntries =>
      $$CatalogueEntriesTableTableManager(_db, _db.catalogueEntries);
  $$WantedEntriesTableTableManager get wantedEntries =>
      $$WantedEntriesTableTableManager(_db, _db.wantedEntries);
  $$RecognitionAuditLogsTableTableManager get recognitionAuditLogs =>
      $$RecognitionAuditLogsTableTableManager(_db, _db.recognitionAuditLogs);
}
