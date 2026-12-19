import 'dart:convert';

import 'package:studyflow/core/result/result.dart';

/// JSON object access that rejects the wrong type, missing required keys,
/// and keys the caller did not list.
final class JsonObject {
  JsonObject._(this._map);

  final Map<String, Object?> _map;

  static Result<JsonObject, String> parse(
    Object? value,
    Set<String> allowedKeys,
  ) {
    if (value is! Map) {
      return const Failure('JSON 必须是对象');
    }
    final map = <String, Object?>{};
    for (final entry in value.entries) {
      final key = entry.key;
      if (key is! String) {
        return const Failure('JSON 键必须是字符串');
      }
      map[key] = entry.value;
    }
    final unknown = map.keys.where((key) => !allowedKeys.contains(key)).toList()
      ..sort();
    if (unknown.isNotEmpty) {
      return Failure('存在未支持的字段：${unknown.join(', ')}');
    }
    return Success(JsonObject._(map));
  }

  Result<String, String> string(String key) {
    if (!_map.containsKey(key) || _map[key] == null) {
      return Failure('缺少字段 $key');
    }
    final value = _map[key];
    if (value is! String) {
      return Failure('字段 $key 必须是字符串');
    }
    return Success(value);
  }

  Result<String?, String> optionalString(String key) {
    if (!_map.containsKey(key) || _map[key] == null) {
      return const Success(null);
    }
    final value = _map[key];
    if (value is! String) {
      return Failure('字段 $key 必须是字符串');
    }
    return Success(value);
  }

  Result<int, String> integer(String key) {
    final value = _map[key];
    if (value is! int) {
      return Failure('字段 $key 必须是整数');
    }
    return Success(value);
  }

  Result<int?, String> optionalInteger(String key) {
    if (!_map.containsKey(key) || _map[key] == null) {
      return const Success(null);
    }
    return integer(key);
  }

  Result<bool, String> boolean(String key) {
    final value = _map[key];
    if (value is! bool) {
      return Failure('字段 $key 必须是布尔值');
    }
    return Success(value);
  }

  Result<bool?, String> optionalBoolean(String key) {
    if (!_map.containsKey(key) || _map[key] == null) {
      return const Success(null);
    }
    return boolean(key).map((value) => value);
  }

  Result<List<Object?>, String> list(String key) {
    final value = _map[key];
    if (value is! List) {
      return Failure('字段 $key 必须是数组');
    }
    return Success(value);
  }

  Result<List<String>, String> stringList(String key) {
    return list(key).flatMap((items) {
      final strings = <String>[];
      for (final item in items) {
        if (item is! String) {
          return Failure('字段 $key 必须是字符串数组');
        }
        strings.add(item);
      }
      return Success(strings);
    });
  }

  Result<List<int>, String> integerList(String key) {
    return list(key).flatMap((items) {
      final numbers = <int>[];
      for (final item in items) {
        if (item is! int) {
          return Failure('字段 $key 必须是整数数组');
        }
        numbers.add(item);
      }
      return Success(numbers);
    });
  }
}

/// Encodes JSON with object keys sorted at every level, so the same value
/// always produces the same bytes.
String encodeCanonicalJson(Object? value) {
  return jsonEncode(_sort(value));
}

Object? _sort(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((key) => key.toString()).toList()..sort();
    return {for (final key in keys) key: _sort(value[key])};
  }
  if (value is List) {
    return [for (final item in value) _sort(item)];
  }
  return value;
}
