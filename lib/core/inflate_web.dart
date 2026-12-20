import 'package:archive/archive.dart';

List<int> inflateArchive(List<int> data) =>
    GZipDecoder().decodeBytes(data, verify: true);
