import 'package:flutter/foundation.dart';

import '../models/foto_dokumentasi.dart';
import '../services/kamera_service.dart';

enum UrutanFoto { terbaru, terlama, judulAsc, judulDesc }

/// State galeri foto dokumentasi.
class DokumentasiProvider extends ChangeNotifier {
  DokumentasiProvider({KameraService? kameraService})
    : _kameraService = kameraService ?? KameraService();

  final KameraService _kameraService;
  final List<FotoDokumentasi> _daftarFoto = [];
  List<FotoDokumentasi> _filteredFoto = [];
  String _query = '';
  UrutanFoto _urutan = UrutanFoto.terbaru;
  bool _sedangMemuat = false;

  List<FotoDokumentasi> get daftarFoto => List.unmodifiable(_daftarFoto);
  List<FotoDokumentasi> get filteredFoto => List.unmodifiable(_filteredFoto);
  String get query => _query;
  UrutanFoto get urutan => _urutan;
  bool get sedangMemuat => _sedangMemuat;
  bool get kosong => _daftarFoto.isEmpty;

  Future<bool> tambahDariKamera() async {
    return _tambahFoto(_kameraService.ambilDariKamera);
  }

  Future<bool> tambahDariGaleri() async {
    return _tambahFoto(_kameraService.pilihDariGaleri);
  }

  Future<bool> _tambahFoto(Future<String?> Function() ambilFoto) async {
    _sedangMemuat = true;
    notifyListeners();
    try {
      final pathFoto = await ambilFoto();
      if (pathFoto == null) return false;
      _daftarFoto.insert(0, FotoDokumentasi.dariPath(pathFoto));
      _applyFilterAndSort();
      return true;
    } finally {
      _sedangMemuat = false;
      notifyListeners();
    }
  }

  /// Menambahkan objek [FotoDokumentasi] yang sudah diambil (mis. dari CameraController).
  void tambahFoto(FotoDokumentasi foto) {
    _daftarFoto.insert(0, foto);
    _applyFilterAndSort();
    notifyListeners();
  }

  void hapusFoto(String id) {
    _daftarFoto.removeWhere((foto) => foto.id == id);
    _applyFilterAndSort();
    notifyListeners();
  }

  /// Menghapus banyak foto sekaligus berdasarkan kumpulan ID terpilih.
  void hapusBanyak(Set<String> ids) {
    if (ids.isEmpty) return;
    _daftarFoto.removeWhere((foto) => ids.contains(foto.id));
    _applyFilterAndSort();
    notifyListeners();
  }

  void ubahJudul(String id, String judulBaru) {
    final indeks = _daftarFoto.indexWhere((foto) => foto.id == id);
    if (indeks == -1) return;
    _daftarFoto[indeks] = _daftarFoto[indeks].copyWith(judul: judulBaru);
    _applyFilterAndSort();
    notifyListeners();
  }

  void cari(String query) {
    _query = query;
    _applyFilterAndSort();
    notifyListeners();
  }

  void ubahUrutan(UrutanFoto urutanBaru) {
    if (_urutan == urutanBaru) return;
    _urutan = urutanBaru;
    _applyFilterAndSort();
    notifyListeners();
  }

  void _applyFilterAndSort() {
    final q = _query.trim().toLowerCase();

    final hasil = q.isEmpty
        ? List<FotoDokumentasi>.from(_daftarFoto)
        : _daftarFoto
              .where((foto) => foto.judul.toLowerCase().contains(q))
              .toList();

    hasil.sort((a, b) {
      switch (_urutan) {
        case UrutanFoto.terbaru:
          return b.waktuAmbil.compareTo(a.waktuAmbil);
        case UrutanFoto.terlama:
          return a.waktuAmbil.compareTo(b.waktuAmbil);
        case UrutanFoto.judulAsc:
          return a.judul.toLowerCase().compareTo(b.judul.toLowerCase());
        case UrutanFoto.judulDesc:
          return b.judul.toLowerCase().compareTo(a.judul.toLowerCase());
      }
    });

    _filteredFoto = hasil;
  }
}
