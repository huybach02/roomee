import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/role_repository.dart';

@immutable
class PermissionCatalogState {
  final List<PermissionCatalogModel>? catalog;
  final String? error;

  const PermissionCatalogState({this.catalog, this.error});

  bool get isLoading => catalog == null && error == null;
}

/// Tải catalog quyền (module → actions, nhãn đã dịch theo ngôn ngữ) từ BE.
class PermissionCatalogCubit extends Cubit<PermissionCatalogState> {
  final IRoleRepository _roleRepository;

  PermissionCatalogCubit({IRoleRepository? repository})
    : _roleRepository = repository ?? RoleRepository(),
      super(const PermissionCatalogState());

  Future<void> load() async {
    emit(const PermissionCatalogState());
    try {
      final catalog = await _roleRepository.getPermissionCatalog();
      if (!isClosed) emit(PermissionCatalogState(catalog: catalog));
    } on ApiException catch (e) {
      if (!isClosed) emit(PermissionCatalogState(error: e.message));
    } catch (e) {
      if (!isClosed) emit(PermissionCatalogState(error: e.toString()));
    }
  }
}
