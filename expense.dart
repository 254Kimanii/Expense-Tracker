import 'package:hive/hive.dart';

part 'expense.g.dart';


@HiveType(typeId: 0)
class Expense {
  @HiveField(0)
  late DateTime createdDate;
  
  @HiveField(1)
  late String category;
  
  @HiveField(2)
  late double amount;
}

@HiveType(typeId: 1)
class Income {
  @HiveField(3)
  late double income;

  @HiveField(4)
  late DateTime dateTime;
}