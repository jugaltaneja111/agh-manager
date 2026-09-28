import 'package:dio/dio.dart';

import '../../core/errors.dart';
import '../models/json_utils.dart';

class ApiBase {
  ApiBase(this.dio);

  final Dio dio;

  Future<Response<dynamic>> _run(
    Future<Response<dynamic>> Function() request,
  ) async {
    try {
      return await request();
    } on DioException catch (error) {
      throw AppError.fromDio(error);
    } catch (error) {
      throw AppError(AppErrorKind.unknown, error.toString());
    }
  }

  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
    ResponseType? responseType,
  }) {
    return _run(
      () => dio.get(
        path,
        queryParameters: query,
        options:
            responseType == null ? null : Options(responseType: responseType),
      ),
    );
  }

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    final response = await get(path, query: query);
    return asMap(response.data);
  }

  Future<List<dynamic>> getJsonList(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    final response = await get(path, query: query);
    return asList(response.data);
  }

  Future<List<int>> getBytes(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    final response = await get(
      path,
      query: query,
      responseType: ResponseType.bytes,
    );
    final data = response.data;
    if (data is List<int>) return data;
    if (data is List) {
      return data.map((element) => (element as num).toInt()).toList();
    }
    return const [];
  }

  Future<Response<dynamic>> post(
    String path, {
    Object? data,
    Map<String, dynamic>? query,
  }) {
    return _run(
      () => dio.post(path, data: data, queryParameters: query),
    );
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Object? data,
    Map<String, dynamic>? query,
  }) async {
    final response = await post(path, data: data, query: query);
    return asMap(response.data);
  }

  Future<List<dynamic>> postJsonList(
    String path, {
    Object? data,
    Map<String, dynamic>? query,
  }) async {
    final response = await post(path, data: data, query: query);
    return asList(response.data);
  }

  Future<Response<dynamic>> put(
    String path, {
    Object? data,
    Map<String, dynamic>? query,
  }) {
    return _run(
      () => dio.put(path, data: data, queryParameters: query),
    );
  }

  Future<Map<String, dynamic>> putJson(
    String path, {
    Object? data,
    Map<String, dynamic>? query,
  }) async {
    final response = await put(path, data: data, query: query);
    return asMap(response.data);
  }
}
