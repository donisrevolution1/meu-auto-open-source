// Modelos de dados do Meu Auto.
// Os nomes dos campos são os mesmos do backup JSON da versão anterior,
// para que o arquivo exportado possa ser importado sem conversão.

double _d(dynamic v) {
  if (v == null || v == '') return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString().replaceAll(',', '.')) ?? 0;
}

double? _dn(dynamic v) {
  if (v == null || v == '') return null;
  final n = _d(v);
  return n == 0 ? null : n;
}

int? _in(dynamic v) {
  final n = _dn(v);
  return n?.round();
}

String _s(dynamic v) => v == null ? '' : v.toString();

DateTime? parseDate(dynamic v) {
  if (v == null || v == '') return null;
  return DateTime.tryParse(v.toString());
}

String? dateToJson(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class Vehicle {
  String id;
  String brand;
  String model;
  int? year;
  String plate;
  double odometer;
  String fuelType;
  String version;
  String notes;

  Vehicle({
    required this.id,
    required this.brand,
    required this.model,
    this.year,
    this.plate = '',
    this.odometer = 0,
    this.fuelType = 'Flex',
    this.version = '',
    this.notes = '',
  });

  String get name => [brand, model].where((e) => e.isNotEmpty).join(' ');
  String get label => '$name${year != null ? ' · $year' : ''}';

  factory Vehicle.fromJson(Map<String, dynamic> j) => Vehicle(
        id: _s(j['id']),
        brand: _s(j['brand']),
        model: _s(j['model']),
        year: _in(j['year']),
        plate: _s(j['plate']),
        odometer: _d(j['odometer']),
        fuelType: _s(j['fuelType']).isEmpty ? 'Flex' : _s(j['fuelType']),
        version: _s(j['version']),
        notes: _s(j['notes']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'brand': brand,
        'model': model,
        'year': year,
        'plate': plate,
        'odometer': odometer,
        'fuelType': fuelType,
        'version': version,
        'notes': notes,
      };
}

class Maintenance {
  String id;
  String vehicleId;
  String? serviceId;
  String name;
  String? partnerId;
  String? professionalId;
  String shop;
  String professional;
  DateTime date;
  double odometer;
  double amount;
  String parts;
  double? nextOdo;
  DateTime? nextDate;
  double alertKm;
  int alertDays;
  int? warrantyServiceMonths;
  double? warrantyServiceKm;
  int? warrantyPartsMonths;
  double? warrantyPartsKm;
  String warrantyNotes;
  String notes;

  /// Peças como lista (salvas uma por linha; registros antigos separados por vírgula).
  List<String> get partsList => parts.split(RegExp(r'[\n,;]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  /// Fotos e arquivos (nota fiscal, peças, orçamento) guardados no aparelho.
  List<String> attachments;

  Maintenance({
    required this.id,
    required this.vehicleId,
    required this.name,
    required this.date,
    this.serviceId,
    this.partnerId,
    this.professionalId,
    this.shop = '',
    this.professional = '',
    this.odometer = 0,
    this.amount = 0,
    this.parts = '',
    this.nextOdo,
    this.nextDate,
    this.alertKm = 1000,
    this.alertDays = 30,
    this.warrantyServiceMonths,
    this.warrantyServiceKm,
    this.warrantyPartsMonths,
    this.warrantyPartsKm,
    this.warrantyNotes = '',
    this.notes = '',
    List<String>? attachments,
  }) : attachments = attachments ?? [];

  factory Maintenance.fromJson(Map<String, dynamic> j) => Maintenance(
        id: _s(j['id']),
        vehicleId: _s(j['vehicleId']),
        serviceId: _s(j['serviceId']).isEmpty ? null : _s(j['serviceId']),
        name: _s(j['name']),
        partnerId: _s(j['partnerId']).isEmpty ? null : _s(j['partnerId']),
        professionalId: _s(j['professionalId']).isEmpty ? null : _s(j['professionalId']),
        shop: _s(j['shop']),
        professional: _s(j['professional']),
        date: parseDate(j['date']) ?? DateTime.now(),
        odometer: _d(j['odometer']),
        amount: _d(j['amount']),
        parts: _s(j['parts']),
        nextOdo: _dn(j['nextOdo']),
        nextDate: parseDate(j['nextDate']),
        alertKm: j['alertKm'] == null || j['alertKm'] == '' ? 1000 : _d(j['alertKm']),
        alertDays: j['alertDays'] == null || j['alertDays'] == '' ? 30 : _d(j['alertDays']).round(),
        warrantyServiceMonths: _in(j['warrantyServiceMonths']),
        warrantyServiceKm: _dn(j['warrantyServiceKm']),
        warrantyPartsMonths: _in(j['warrantyPartsMonths']),
        warrantyPartsKm: _dn(j['warrantyPartsKm']),
        warrantyNotes: _s(j['warrantyNotes']),
        notes: _s(j['notes']),
        attachments: ((j['attachments'] as List?) ?? []).map((e) => e.toString()).where((e) => e.isNotEmpty).toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'vehicleId': vehicleId,
        'attachments': attachments,
        'serviceId': serviceId ?? '',
        'name': name,
        'partnerId': partnerId ?? '',
        'professionalId': professionalId ?? '',
        'shop': shop,
        'professional': professional,
        'date': dateToJson(date),
        'odometer': odometer,
        'amount': amount,
        'parts': parts,
        'nextOdo': nextOdo ?? '',
        'nextDate': dateToJson(nextDate) ?? '',
        'alertKm': alertKm,
        'alertDays': alertDays,
        'warrantyServiceMonths': warrantyServiceMonths ?? '',
        'warrantyServiceKm': warrantyServiceKm ?? '',
        'warrantyPartsMonths': warrantyPartsMonths ?? '',
        'warrantyPartsKm': warrantyPartsKm ?? '',
        'warrantyNotes': warrantyNotes,
        'notes': notes,
      };
}

class ServiceItem {
  String id;
  String name;
  String category;
  double? intervalKm;
  int? intervalMonths;
  double referencePrice;
  int? warrantyMonths;
  String description;

  ServiceItem({
    required this.id,
    required this.name,
    this.category = 'Motor',
    this.intervalKm,
    this.intervalMonths,
    this.referencePrice = 0,
    this.warrantyMonths,
    this.description = '',
  });

  factory ServiceItem.fromJson(Map<String, dynamic> j) => ServiceItem(
        id: _s(j['id']),
        name: _s(j['name']),
        category: _s(j['category']).isEmpty ? 'Outros' : _s(j['category']),
        intervalKm: _dn(j['intervalKm']),
        intervalMonths: _in(j['intervalMonths']),
        referencePrice: _d(j['referencePrice']),
        warrantyMonths: _in(j['warrantyMonths']),
        description: _s(j['description']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'intervalKm': intervalKm ?? '',
        'intervalMonths': intervalMonths ?? '',
        'referencePrice': referencePrice,
        'warrantyMonths': warrantyMonths ?? '',
        'description': description,
      };
}

/// Parceiro: um ESTABELECIMENTO (oficina, loja, posto...) ou um PROFISSIONAL
/// (mecânico, eletricista...). O profissional pode, opcionalmente, estar
/// vinculado a um estabelecimento — mas não precisa.
class Partner {
  static const establishment = 'estabelecimento';
  static const professionalKind = 'profissional';

  String id;
  String kind;
  String? establishmentId;
  String name;
  String type;
  String professional;
  String document;
  String phone;
  String whatsapp;
  String specialty;
  String address;
  String email;
  String notes;

  bool get isProfessional => kind == professionalKind;

  Partner({
    required this.id,
    required this.name,
    this.kind = establishment,
    this.establishmentId,
    this.type = 'Oficina',
    this.professional = '',
    this.document = '',
    this.phone = '',
    this.whatsapp = '',
    this.specialty = '',
    this.address = '',
    this.email = '',
    this.notes = '',
  });

  factory Partner.fromJson(Map<String, dynamic> j) => Partner(
        id: _s(j['id']),
        // Cadastros antigos não tinham "kind": deduz pelo tipo.
        kind: _s(j['kind']).isNotEmpty
            ? _s(j['kind'])
            : (_s(j['type']) == 'Profissional' ? professionalKind : establishment),
        establishmentId: _s(j['establishmentId']).isEmpty ? null : _s(j['establishmentId']),
        name: _s(j['name']),
        type: _s(j['type']).isEmpty ? 'Outro' : _s(j['type']),
        professional: _s(j['professional']),
        document: _s(j['document']),
        phone: _s(j['phone']),
        whatsapp: _s(j['whatsapp']),
        specialty: _s(j['specialty']),
        address: _s(j['address']),
        email: _s(j['email']),
        notes: _s(j['notes']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'establishmentId': establishmentId ?? '',
        'name': name,
        'type': type,
        'professional': professional,
        'document': document,
        'phone': phone,
        'whatsapp': whatsapp,
        'specialty': specialty,
        'address': address,
        'email': email,
        'notes': notes,
      };
}

class Fuel {
  String id;
  String vehicleId;
  DateTime date;
  double odometer;
  String fuelType;
  double liters;
  double pricePerLiter;
  double total;
  bool fullTank;

  Fuel({
    required this.id,
    required this.vehicleId,
    required this.date,
    this.odometer = 0,
    this.fuelType = 'Gasolina',
    this.liters = 0,
    this.pricePerLiter = 0,
    this.total = 0,
    this.fullTank = true,
  });

  factory Fuel.fromJson(Map<String, dynamic> j) => Fuel(
        id: _s(j['id']),
        vehicleId: _s(j['vehicleId']),
        date: parseDate(j['date']) ?? DateTime.now(),
        odometer: _d(j['odometer']),
        fuelType: _s(j['fuelType']).isEmpty ? 'Gasolina' : _s(j['fuelType']),
        liters: _d(j['liters']),
        pricePerLiter: _d(j['pricePerLiter']),
        total: _d(j['total']),
        fullTank: _s(j['fullTank']) != 'nao',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'vehicleId': vehicleId,
        'date': dateToJson(date),
        'odometer': odometer,
        'fuelType': fuelType,
        'liters': liters,
        'pricePerLiter': pricePerLiter,
        'total': total,
        'fullTank': fullTank ? 'sim' : 'nao',
      };
}

class Expense {
  String id;
  String vehicleId;
  String description;
  String category;
  DateTime date;
  double amount;
  String payment;
  String notes;

  Expense({
    required this.id,
    required this.vehicleId,
    required this.description,
    required this.date,
    this.category = 'Outros',
    this.amount = 0,
    this.payment = 'Pix',
    this.notes = '',
  });

  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
        id: _s(j['id']),
        vehicleId: _s(j['vehicleId']),
        description: _s(j['description']),
        category: _s(j['category']).isEmpty ? 'Outros' : _s(j['category']),
        date: parseDate(j['date']) ?? DateTime.now(),
        amount: _d(j['amount']),
        payment: _s(j['payment']),
        notes: _s(j['notes']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'vehicleId': vehicleId,
        'description': description,
        'category': category,
        'date': dateToJson(date),
        'amount': amount,
        'payment': payment,
        'notes': notes,
      };
}

class VehicleDocument {
  String id;
  String vehicleId;
  String name;
  String type;
  DateTime? dueDate;
  double amount;
  DateTime? paidDate;
  String attachmentPath;
  String attachmentType;
  String notes;

  VehicleDocument({
    required this.id,
    required this.vehicleId,
    required this.name,
    this.type = 'IPVA',
    this.dueDate,
    this.amount = 0,
    this.paidDate,
    this.attachmentPath = '',
    this.attachmentType = '',
    this.notes = '',
  });

  bool get isPaid => paidDate != null;

  factory VehicleDocument.fromJson(Map<String, dynamic> j) => VehicleDocument(
        id: _s(j['id']),
        vehicleId: _s(j['vehicleId']),
        name: _s(j['name']),
        type: _s(j['type']).isEmpty ? 'Outro' : _s(j['type']),
        dueDate: parseDate(j['dueDate']),
        amount: _d(j['amount']),
        // Na versão anterior, "date" era a data de pagamento.
        paidDate: parseDate(j['paidDate'] ?? j['date']),
        attachmentPath: _s(j['attachmentPath']),
        attachmentType: _s(j['attachmentType'] ?? j['fileType']),
        notes: _s(j['notes']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'vehicleId': vehicleId,
        'name': name,
        'type': type,
        'dueDate': dateToJson(dueDate) ?? '',
        'amount': amount,
        'paidDate': dateToJson(paidDate) ?? '',
        'attachmentPath': attachmentPath,
        'attachmentType': attachmentType,
        'notes': notes,
      };
}
