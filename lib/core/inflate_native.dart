import 'dart:io';

List<int> inflateArchive(List<int> data) => gzip.decode(data);
