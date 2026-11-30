import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/driver_photo_exception.dart';
import '../domain/driver_photo_picker.dart';
import '../domain/driver_photo_repository.dart';

/// Shared profile-photo state for the signed-in [driverId].
class DriverPhotoState {
  final ImageProvider? photo;
  final bool loading;
  final bool saving;

  const DriverPhotoState({
    this.photo,
    this.loading = false,
    this.saving = false,
  });

  bool get hasPhoto => photo != null;

  DriverPhotoState copyWith({
    ImageProvider? photo,
    bool clearPhoto = false,
    bool? loading,
    bool? saving,
  }) {
    return DriverPhotoState(
      photo: clearPhoto ? null : (photo ?? this.photo),
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
    );
  }
}

enum DriverPhotoActionResult { cancelled, saved, failed }

/// Crops [source] bytes. Returns cropped bytes, or null when cancelled.
typedef DriverPhotoCropFn = Future<Uint8List?> Function(Uint8List source);

class DriverPhotoCubit extends Cubit<DriverPhotoState> {
  final String driverId;
  final DriverPhotoRepository repository;
  final DriverPhotoPicker picker;

  /// True from pick start through persist/cancel so duplicate replace calls
  /// cannot run concurrently (including during the crop UI).
  var _replaceInFlight = false;

  DriverPhotoCubit({
    required this.driverId,
    required this.repository,
    required this.picker,
  }) : super(const DriverPhotoState(loading: true));

  Future<void> load() async {
    emit(state.copyWith(loading: true));
    try {
      final photo = await repository.load(driverId);
      if (isClosed) return;
      if (photo == null) {
        emit(const DriverPhotoState());
      } else {
        emit(DriverPhotoState(photo: MemoryImage(photo.bytes)));
      }
    } catch (_) {
      if (!isClosed) emit(const DriverPhotoState());
    }
  }

  Future<DriverPhotoActionResult> takePhoto({required DriverPhotoCropFn crop}) =>
      _replace(picker.takePhoto, crop);

  Future<DriverPhotoActionResult> chooseGallery({
    required DriverPhotoCropFn crop,
  }) => _replace(picker.chooseGallery, crop);

  Future<DriverPhotoActionResult> removePhoto() async {
    if (!state.hasPhoto || state.saving) {
      return DriverPhotoActionResult.cancelled;
    }
    final previous = state.photo;
    emit(state.copyWith(saving: true));
    try {
      await repository.remove(driverId);
      if (isClosed) return DriverPhotoActionResult.saved;
      emit(const DriverPhotoState());
      return DriverPhotoActionResult.saved;
    } on DriverPhotoException {
      if (!isClosed) {
        emit(DriverPhotoState(photo: previous));
      }
      return DriverPhotoActionResult.failed;
    } catch (_) {
      if (!isClosed) {
        emit(DriverPhotoState(photo: previous));
      }
      return DriverPhotoActionResult.failed;
    }
  }

  Future<DriverPhotoActionResult> _replace(
    Future<DriverPhotoPick?> Function() pick,
    DriverPhotoCropFn crop,
  ) async {
    if (state.saving || _replaceInFlight) {
      return DriverPhotoActionResult.cancelled;
    }
    _replaceInFlight = true;
    final previous = state.photo;
    try {
      late final DriverPhotoPick? chosen;
      try {
        chosen = await pick();
      } on DriverPhotoException {
        return DriverPhotoActionResult.failed;
      } catch (_) {
        return DriverPhotoActionResult.failed;
      }
      if (chosen == null) return DriverPhotoActionResult.cancelled;

      late final Uint8List? cropped;
      try {
        cropped = await crop(chosen.bytes);
      } on DriverPhotoException {
        return DriverPhotoActionResult.failed;
      } catch (_) {
        return DriverPhotoActionResult.failed;
      }
      if (cropped == null) return DriverPhotoActionResult.cancelled;
      if (cropped.isEmpty) return DriverPhotoActionResult.failed;

      emit(state.copyWith(photo: previous, saving: true));
      try {
        await repository.replaceFromBytes(driverId, cropped);
        final photo = await repository.load(driverId);
        if (isClosed) return DriverPhotoActionResult.saved;
        if (photo == null) {
          emit(DriverPhotoState(photo: previous));
          return DriverPhotoActionResult.failed;
        }
        emit(DriverPhotoState(photo: MemoryImage(photo.bytes)));
        return DriverPhotoActionResult.saved;
      } on DriverPhotoException {
        if (!isClosed) emit(DriverPhotoState(photo: previous));
        return DriverPhotoActionResult.failed;
      } catch (_) {
        if (!isClosed) emit(DriverPhotoState(photo: previous));
        return DriverPhotoActionResult.failed;
      }
    } finally {
      _replaceInFlight = false;
    }
  }
}
