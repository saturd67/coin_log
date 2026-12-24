import 'dart:core';

import 'package:flutter/material.dart';

enum IconCategory {
  food(name: "food", value: "Food"),
  entertainment(name: "entertainment", value: "Entertainment"),
  sports(name: "sports", value: "Sports"),
  shopping(name: "shopping", value: "Shopping"),
  transportation(name: "transportation", value: "Transportation"),
  travel(name: "travel", value: "Travel"),
  home(name: "home", value: "Home & Bills"),
  health(name: "health", value: "Health & Beauty"),
  life(name: "life", value: "Life"),
  education(name: "education", value: "Education & Work"),
  income(name: "income", value: "Income"),
  finance(name: "finance", value: "Finance"),
  account(name: "account", value: "Account"),
  investment(name: "investment", value: "Savings & Investment"),
  other(name: "other", value: "Other");

  final String name;
  final Object value;

  const IconCategory({required this.name, required this.value});
}

class CoinLogIcon {
  final IconCategory category;
  final String name;
  final IconData iconData;

  CoinLogIcon({
    required this.category,
    required this.name,
    required this.iconData
  });
}

Map<String, CoinLogIcon> transactionCategoryIconMap = {
  "restaurant": CoinLogIcon(category: IconCategory.food, name: "Restaurant", iconData: Icons.restaurant),
  "burger": CoinLogIcon(category: IconCategory.food, name: "Local Dining", iconData: Icons.local_dining),
  "breakfast_dining": CoinLogIcon(category: IconCategory.food, name: "Breakfast", iconData: Icons.breakfast_dining),
  "lunch_dining": CoinLogIcon(category: IconCategory.food, name: "Lunch Dining", iconData: Icons.lunch_dining),
  "dinner_dining": CoinLogIcon(category: IconCategory.food, name: "Dinner", iconData: Icons.dinner_dining),
  "fastfood": CoinLogIcon(category: IconCategory.food, name: "Fast Food", iconData: Icons.fastfood),
  "rice_bowl": CoinLogIcon(category: IconCategory.food, name: "Rice", iconData: Icons.rice_bowl),
  "ramen_dining": CoinLogIcon(category: IconCategory.food, name: "Noodles", iconData: Icons.ramen_dining),
  "set_meal": CoinLogIcon(category: IconCategory.food, name: "Set Meal", iconData: Icons.set_meal),
  "local_pizza": CoinLogIcon(category: IconCategory.food, name: "Pizza", iconData: Icons.local_pizza),
  "bakery_dining": CoinLogIcon(category: IconCategory.food, name: "Bakery", iconData: Icons.bakery_dining),
  "cookie": CoinLogIcon(category: IconCategory.food, name: "Snacks", iconData: Icons.cookie),
  "icecream": CoinLogIcon(category: IconCategory.food, name: "Ice Cream", iconData: Icons.icecream),
  "coffee": CoinLogIcon(category: IconCategory.food, name: "Coffee", iconData: Icons.coffee),
  "emoji_food_beverage": CoinLogIcon(category: IconCategory.food, name: "Tea", iconData: Icons.emoji_food_beverage),
  "local_drink": CoinLogIcon(category: IconCategory.food, name: "Local Drink", iconData: Icons.local_drink),
  "local_bar": CoinLogIcon(category: IconCategory.food, name: "Alcohol", iconData: Icons.local_bar),
  "takeout_dining": CoinLogIcon(category: IconCategory.food, name: "Takeout", iconData: Icons.takeout_dining),
  "delivery_dining": CoinLogIcon(category: IconCategory.food, name: "Delivery", iconData: Icons.delivery_dining),

  "local_grocery_store": CoinLogIcon(category: IconCategory.shopping, name: "Grocery Store", iconData: Icons.local_grocery_store),
  "add_shopping_cart": CoinLogIcon(category: IconCategory.shopping, name: "Add to Cart", iconData: Icons.add_shopping_cart),
  "shopping_basket": CoinLogIcon(category: IconCategory.shopping, name: "Basket", iconData: Icons.shopping_basket),
  "shopping_bag": CoinLogIcon(category: IconCategory.shopping, name: "Shopping", iconData: Icons.shopping_bag),
  "storefront": CoinLogIcon(category: IconCategory.shopping, name: "Store", iconData: Icons.storefront),
  "local_convenience_store": CoinLogIcon(category: IconCategory.shopping, name: "Mini Mart", iconData: Icons.local_convenience_store),
  "checkroom": CoinLogIcon(category: IconCategory.shopping, name: "Checkroom", iconData: Icons.checkroom),
  "backpack": CoinLogIcon(category: IconCategory.shopping, name: "Bags", iconData: Icons.backpack),
  "watch": CoinLogIcon(category: IconCategory.shopping, name: "Accessories", iconData: Icons.watch),
  "diamond": CoinLogIcon(category: IconCategory.shopping, name: "Jewelry", iconData: Icons.diamond),
  "devices": CoinLogIcon(category: IconCategory.shopping, name: "Electronics", iconData: Icons.devices),
  "chair": CoinLogIcon(category: IconCategory.shopping, name: "Furniture", iconData: Icons.chair),
  "kitchen": CoinLogIcon(category: IconCategory.shopping, name: "Appliances", iconData: Icons.kitchen),
  "toys": CoinLogIcon(category: IconCategory.shopping, name: "Toys", iconData: Icons.toys),
  "local_shipping": CoinLogIcon(category: IconCategory.shopping, name: "Shipping", iconData: Icons.local_shipping),
  "local_offer": CoinLogIcon(category: IconCategory.shopping, name: "Deals", iconData: Icons.local_offer),

  "directions_car": CoinLogIcon(category: IconCategory.transportation, name: "Car", iconData: Icons.directions_car),
  "commute": CoinLogIcon(category: IconCategory.transportation, name: "Commute", iconData: Icons.commute),
  "directions_bus": CoinLogIcon(category: IconCategory.transportation, name: "Bus", iconData: Icons.directions_bus),
  "train": CoinLogIcon(category: IconCategory.transportation, name: "Train", iconData: Icons.train),
  "local_taxi": CoinLogIcon(category: IconCategory.transportation, name: "Taxi", iconData: Icons.local_taxi),
  "airport_shuttle": CoinLogIcon(category: IconCategory.transportation, name: "Shuttle", iconData: Icons.airport_shuttle),
  "two_wheeler": CoinLogIcon(category: IconCategory.transportation, name: "Motorcycle", iconData: Icons.two_wheeler),
  "directions_bike": CoinLogIcon(category: IconCategory.transportation, name: "Bicycle", iconData: Icons.directions_bike),
  "directions_boat": CoinLogIcon(category: IconCategory.transportation, name: "Ferry", iconData: Icons.directions_boat),
  "local_gas_station": CoinLogIcon(category: IconCategory.transportation, name: "Fuel", iconData: Icons.local_gas_station),
  "ev_station": CoinLogIcon(category: IconCategory.transportation, name: "EV Charging", iconData: Icons.ev_station),
  "local_parking": CoinLogIcon(category: IconCategory.transportation, name: "Parking", iconData: Icons.local_parking),
  "toll": CoinLogIcon(category: IconCategory.transportation, name: "Toll", iconData: Icons.toll),
  "car_repair": CoinLogIcon(category: IconCategory.transportation, name: "Car Service", iconData: Icons.car_repair),
  "local_car_wash": CoinLogIcon(category: IconCategory.transportation, name: "Car Wash", iconData: Icons.local_car_wash),

  "travel_explore": CoinLogIcon(category: IconCategory.travel, name: "Explore", iconData: Icons.travel_explore),
  "flight_takeoff": CoinLogIcon(category: IconCategory.travel, name: "Flight", iconData: Icons.flight_takeoff),
  "hotel": CoinLogIcon(category: IconCategory.travel, name: "Hotel", iconData: Icons.hotel),
  "holiday_village": CoinLogIcon(category: IconCategory.travel, name: "Homestay", iconData: Icons.holiday_village),
  "luggage": CoinLogIcon(category: IconCategory.travel, name: "Luggage", iconData: Icons.luggage),
  "car_rental": CoinLogIcon(category: IconCategory.travel, name: "Car Rental", iconData: Icons.car_rental),
  "map": CoinLogIcon(category: IconCategory.travel, name: "Trip", iconData: Icons.map),
  "tour": CoinLogIcon(category: IconCategory.travel, name: "Tour", iconData: Icons.tour),
  "beach_access": CoinLogIcon(category: IconCategory.travel, name: "Beach", iconData: Icons.beach_access),
  "sailing": CoinLogIcon(category: IconCategory.travel, name: "Cruise", iconData: Icons.sailing),
  "museum": CoinLogIcon(category: IconCategory.travel, name: "Museum", iconData: Icons.museum),
  "landscape": CoinLogIcon(category: IconCategory.travel, name: "Sightseeing", iconData: Icons.landscape),

  "live_tv": CoinLogIcon(category: IconCategory.entertainment, name: "Live TV", iconData: Icons.live_tv),
  "sports_esports": CoinLogIcon(category: IconCategory.entertainment, name: "Esports", iconData: Icons.sports_esports),
  "movie": CoinLogIcon(category: IconCategory.entertainment, name: "Movie", iconData: Icons.movie),
  "subscriptions": CoinLogIcon(category: IconCategory.entertainment, name: "Subscription", iconData: Icons.subscriptions),
  "music_note": CoinLogIcon(category: IconCategory.entertainment, name: "Music", iconData: Icons.music_note),
  "mic": CoinLogIcon(category: IconCategory.entertainment, name: "Karaoke", iconData: Icons.mic),
  "stadium": CoinLogIcon(category: IconCategory.entertainment, name: "Concert", iconData: Icons.stadium),
  "theater_comedy": CoinLogIcon(category: IconCategory.entertainment, name: "Theater", iconData: Icons.theater_comedy),
  "local_play": CoinLogIcon(category: IconCategory.entertainment, name: "Tickets", iconData: Icons.local_play),
  "attractions": CoinLogIcon(category: IconCategory.entertainment, name: "Theme Park", iconData: Icons.attractions),
  "festival": CoinLogIcon(category: IconCategory.entertainment, name: "Festival", iconData: Icons.festival),
  "nightlife": CoinLogIcon(category: IconCategory.entertainment, name: "Nightlife", iconData: Icons.nightlife),
  "casino": CoinLogIcon(category: IconCategory.entertainment, name: "Casino", iconData: Icons.casino),
  "photo_camera": CoinLogIcon(category: IconCategory.entertainment, name: "Photography", iconData: Icons.photo_camera),
  "palette": CoinLogIcon(category: IconCategory.entertainment, name: "Art", iconData: Icons.palette),
  "extension": CoinLogIcon(category: IconCategory.entertainment, name: "Hobby", iconData: Icons.extension),

  "sports": CoinLogIcon(category: IconCategory.sports, name: "Sports", iconData: Icons.sports),
  "fitness_center": CoinLogIcon(category: IconCategory.sports, name: "Gym", iconData: Icons.fitness_center),
  "self_improvement": CoinLogIcon(category: IconCategory.sports, name: "Yoga", iconData: Icons.self_improvement),
  "directions_run": CoinLogIcon(category: IconCategory.sports, name: "Running", iconData: Icons.directions_run),
  "hiking": CoinLogIcon(category: IconCategory.sports, name: "Hiking", iconData: Icons.hiking),
  "pool": CoinLogIcon(category: IconCategory.sports, name: "Swimming", iconData: Icons.pool),
  "sports_soccer": CoinLogIcon(category: IconCategory.sports, name: "Soccer", iconData: Icons.sports_soccer),
  "sports_basketball": CoinLogIcon(category: IconCategory.sports, name: "Basketball", iconData: Icons.sports_basketball),
  "sports_volleyball": CoinLogIcon(category: IconCategory.sports, name: "Volleyball", iconData: Icons.sports_volleyball),
  "sports_tennis": CoinLogIcon(category: IconCategory.sports, name: "Tennis", iconData: Icons.sports_tennis),
  "sports_golf": CoinLogIcon(category: IconCategory.sports, name: "Golf", iconData: Icons.sports_golf),
  "sports_martial_arts": CoinLogIcon(category: IconCategory.sports, name: "Martial Arts", iconData: Icons.sports_martial_arts),

  "home": CoinLogIcon(category: IconCategory.home, name: "Home", iconData: Icons.home),
  "key": CoinLogIcon(category: IconCategory.home, name: "Rent", iconData: Icons.key),
  "real_estate_agent": CoinLogIcon(category: IconCategory.home, name: "Mortgage", iconData: Icons.real_estate_agent),
  "apartment": CoinLogIcon(category: IconCategory.home, name: "Apartment", iconData: Icons.apartment),
  "bolt": CoinLogIcon(category: IconCategory.home, name: "Electricity", iconData: Icons.bolt),
  "water_drop": CoinLogIcon(category: IconCategory.home, name: "Water", iconData: Icons.water_drop),
  "propane_tank": CoinLogIcon(category: IconCategory.home, name: "Gas", iconData: Icons.propane_tank),
  "wifi": CoinLogIcon(category: IconCategory.home, name: "Internet", iconData: Icons.wifi),
  "phone": CoinLogIcon(category: IconCategory.home, name: "Phone Bill", iconData: Icons.phone),
  "sim_card": CoinLogIcon(category: IconCategory.home, name: "Mobile Plan", iconData: Icons.sim_card),
  "ac_unit": CoinLogIcon(category: IconCategory.home, name: "Air Con", iconData: Icons.ac_unit),
  "cleaning": CoinLogIcon(category: IconCategory.home, name: "Cleaning", iconData: Icons.cleaning_services),
  "local_laundry_service": CoinLogIcon(category: IconCategory.home, name: "Laundry", iconData: Icons.local_laundry_service),
  "handyman": CoinLogIcon(category: IconCategory.home, name: "Repairs", iconData: Icons.handyman),
  "format_paint": CoinLogIcon(category: IconCategory.home, name: "Renovation", iconData: Icons.format_paint),
  "yard": CoinLogIcon(category: IconCategory.home, name: "Garden", iconData: Icons.yard),

  "health_and_safety": CoinLogIcon(category: IconCategory.health, name: "Health", iconData: Icons.health_and_safety),
  "local_hospital": CoinLogIcon(category: IconCategory.health, name: "Hospital", iconData: Icons.local_hospital),
  "medical_services": CoinLogIcon(category: IconCategory.health, name: "Clinic", iconData: Icons.medical_services),
  "local_pharmacy": CoinLogIcon(category: IconCategory.health, name: "Pharmacy", iconData: Icons.local_pharmacy),
  "medication": CoinLogIcon(category: IconCategory.health, name: "Medicine", iconData: Icons.medication),
  "vaccines": CoinLogIcon(category: IconCategory.health, name: "Vaccine", iconData: Icons.vaccines),
  "monitor_heart": CoinLogIcon(category: IconCategory.health, name: "Checkup", iconData: Icons.monitor_heart),
  "psychology": CoinLogIcon(category: IconCategory.health, name: "Therapy", iconData: Icons.psychology),
  "visibility": CoinLogIcon(category: IconCategory.health, name: "Eye Care", iconData: Icons.visibility),
  "cut": CoinLogIcon(category: IconCategory.health, name: "Cut", iconData: Icons.cut),
  "spa": CoinLogIcon(category: IconCategory.health, name: "Spa", iconData: Icons.spa),
  "face_retouching_natural": CoinLogIcon(category: IconCategory.health, name: "Skincare", iconData: Icons.face_retouching_natural),
  "brush": CoinLogIcon(category: IconCategory.health, name: "Makeup", iconData: Icons.brush),
  "soap": CoinLogIcon(category: IconCategory.health, name: "Toiletries", iconData: Icons.soap),

  "family_restroom": CoinLogIcon(category: IconCategory.life, name: "Family", iconData: Icons.family_restroom),
  "emoji_people": CoinLogIcon(category: IconCategory.life, name: "People", iconData: Icons.emoji_people),
  "bedtime": CoinLogIcon(category: IconCategory.life, name: "Bedtime", iconData: Icons.bedtime),
  "child_friendly": CoinLogIcon(category: IconCategory.life, name: "Baby", iconData: Icons.child_friendly),
  "child_care": CoinLogIcon(category: IconCategory.life, name: "Child Care", iconData: Icons.child_care),
  "pregnant_woman": CoinLogIcon(category: IconCategory.life, name: "Maternity", iconData: Icons.pregnant_woman),
  "elderly": CoinLogIcon(category: IconCategory.life, name: "Elderly", iconData: Icons.elderly),
  "diversity_3": CoinLogIcon(category: IconCategory.life, name: "Friends", iconData: Icons.diversity_3),
  "favorite": CoinLogIcon(category: IconCategory.life, name: "Love", iconData: Icons.favorite),
  "pets": CoinLogIcon(category: IconCategory.life, name: "Pets", iconData: Icons.pets),
  "card_giftcard": CoinLogIcon(category: IconCategory.life, name: "Gift", iconData: Icons.card_giftcard),
  "cake": CoinLogIcon(category: IconCategory.life, name: "Birthday", iconData: Icons.cake),
  "celebration": CoinLogIcon(category: IconCategory.life, name: "Celebration", iconData: Icons.celebration),
  "local_florist": CoinLogIcon(category: IconCategory.life, name: "Flowers", iconData: Icons.local_florist),
  "volunteer_activism": CoinLogIcon(category: IconCategory.life, name: "Donation", iconData: Icons.volunteer_activism),
  "event": CoinLogIcon(category: IconCategory.life, name: "Event", iconData: Icons.event),
  "smoking_rooms": CoinLogIcon(category: IconCategory.life, name: "Smoking", iconData: Icons.smoking_rooms),

  "school": CoinLogIcon(category: IconCategory.education, name: "School", iconData: Icons.school),
  "local_library": CoinLogIcon(category: IconCategory.education, name: "Tuition", iconData: Icons.local_library),
  "cast_for_education": CoinLogIcon(category: IconCategory.education, name: "Online Class", iconData: Icons.cast_for_education),
  "translate": CoinLogIcon(category: IconCategory.education, name: "Language", iconData: Icons.translate),
  "co_present": CoinLogIcon(category: IconCategory.education, name: "Training", iconData: Icons.co_present),
  "workspace_premium": CoinLogIcon(category: IconCategory.education, name: "Certificate", iconData: Icons.workspace_premium),
  "menu_book": CoinLogIcon(category: IconCategory.education, name: "Books", iconData: Icons.menu_book),
  "draw": CoinLogIcon(category: IconCategory.education, name: "Stationery", iconData: Icons.draw),
  "print": CoinLogIcon(category: IconCategory.education, name: "Printing", iconData: Icons.print),
  "computer": CoinLogIcon(category: IconCategory.education, name: "Computer", iconData: Icons.computer),
  "cloud": CoinLogIcon(category: IconCategory.education, name: "Cloud", iconData: Icons.cloud),
  "work": CoinLogIcon(category: IconCategory.education, name: "Work", iconData: Icons.work),
  "business_center": CoinLogIcon(category: IconCategory.education, name: "Business", iconData: Icons.business_center),
  "badge": CoinLogIcon(category: IconCategory.education, name: "License", iconData: Icons.badge),
  "campaign": CoinLogIcon(category: IconCategory.education, name: "Marketing", iconData: Icons.campaign),

  "payments": CoinLogIcon(category: IconCategory.income, name: "Salary", iconData: Icons.payments),
  "monetization_on": CoinLogIcon(category: IconCategory.income, name: "Bonus", iconData: Icons.monetization_on),
  "work_history": CoinLogIcon(category: IconCategory.income, name: "Overtime", iconData: Icons.work_history),
  "handshake": CoinLogIcon(category: IconCategory.income, name: "Commission", iconData: Icons.handshake),
  "point_of_sale": CoinLogIcon(category: IconCategory.income, name: "Sales", iconData: Icons.point_of_sale),
  "attach_money": CoinLogIcon(category: IconCategory.income, name: "Side Income", iconData: Icons.attach_money),
  "account_balance_wallet": CoinLogIcon(category: IconCategory.income, name: "Allowance", iconData: Icons.account_balance_wallet),
  "percent": CoinLogIcon(category: IconCategory.income, name: "Dividend", iconData: Icons.percent),
  "assignment_return": CoinLogIcon(category: IconCategory.income, name: "Refund", iconData: Icons.assignment_return),
  "loyalty": CoinLogIcon(category: IconCategory.income, name: "Cashback", iconData: Icons.loyalty),
  "emoji_events": CoinLogIcon(category: IconCategory.income, name: "Prize", iconData: Icons.emoji_events),

  "receipt_long": CoinLogIcon(category: IconCategory.finance, name: "Receipt", iconData: Icons.receipt_long),
  "price_check": CoinLogIcon(category: IconCategory.finance, name: "Price Check", iconData: Icons.price_check),
  "credit_score": CoinLogIcon(category: IconCategory.finance, name: "Credit Score", iconData: Icons.credit_score),
  "account_balance": CoinLogIcon(category: IconCategory.finance, name: "Bank", iconData: Icons.account_balance),
  "savings": CoinLogIcon(category: IconCategory.finance, name: "Savings", iconData: Icons.savings),
  "trending_up": CoinLogIcon(category: IconCategory.finance, name: "Investment", iconData: Icons.trending_up),
  "candlestick_chart": CoinLogIcon(category: IconCategory.finance, name: "Stocks", iconData: Icons.candlestick_chart),
  "currency_bitcoin": CoinLogIcon(category: IconCategory.finance, name: "Crypto", iconData: Icons.currency_bitcoin),
  "currency_exchange": CoinLogIcon(category: IconCategory.finance, name: "Exchange", iconData: Icons.currency_exchange),
  "add_card": CoinLogIcon(category: IconCategory.finance, name: "Top Up", iconData: Icons.add_card),
  "shield": CoinLogIcon(category: IconCategory.finance, name: "Insurance", iconData: Icons.shield),
  "request_quote": CoinLogIcon(category: IconCategory.finance, name: "Tax", iconData: Icons.request_quote),
  "money_off": CoinLogIcon(category: IconCategory.finance, name: "Debt", iconData: Icons.money_off),
  "gavel": CoinLogIcon(category: IconCategory.finance, name: "Fines", iconData: Icons.gavel),

  "info": CoinLogIcon(category: IconCategory.other, name: "Information", iconData: Icons.info),
  "star": CoinLogIcon(category: IconCategory.other, name: "Favorites", iconData: Icons.star),
  "category": CoinLogIcon(category: IconCategory.other, name: "General", iconData: Icons.category),
  "more_horiz": CoinLogIcon(category: IconCategory.other, name: "Misc", iconData: Icons.more_horiz),
  "help": CoinLogIcon(category: IconCategory.other, name: "Unknown", iconData: Icons.help),
  "autorenew": CoinLogIcon(category: IconCategory.other, name: "Recurring", iconData: Icons.autorenew),
  "miscellaneous_services": CoinLogIcon(category: IconCategory.other, name: "Services", iconData: Icons.miscellaneous_services),
  "warning": CoinLogIcon(category: IconCategory.other, name: "Emergency", iconData: Icons.warning),
  "push_pin": CoinLogIcon(category: IconCategory.other, name: "Important", iconData: Icons.push_pin),
  "flag": CoinLogIcon(category: IconCategory.other, name: "Goal", iconData: Icons.flag),
  "label": CoinLogIcon(category: IconCategory.other, name: "Tag", iconData: Icons.label),
};

Map<String, CoinLogIcon> accountIconMap = {
  "account_balance": CoinLogIcon(category: IconCategory.account, name: "Bank", iconData: Icons.account_balance),
  "money": CoinLogIcon(category: IconCategory.account, name: "Cash", iconData: Icons.money),
  "credit_card": CoinLogIcon(category: IconCategory.account, name: "Card", iconData: Icons.credit_card),
  "payment": CoinLogIcon(category: IconCategory.account, name: "Payment", iconData: Icons.payment),
  "phonelink_ring": CoinLogIcon(category: IconCategory.account, name: "E-Wallet", iconData: Icons.phonelink_ring),
  "monetization_on": CoinLogIcon(category: IconCategory.account, name: "E-Wallet", iconData: Icons.monetization_on),
  "card_giftcard": CoinLogIcon(category: IconCategory.account, name: "Gift Card", iconData: Icons.card_giftcard),
  "account_balance_wallet": CoinLogIcon(category: IconCategory.account, name: "Wallet", iconData: Icons.account_balance_wallet),
  "wallet": CoinLogIcon(category: IconCategory.account, name: "Petty Cash", iconData: Icons.wallet),
  "atm": CoinLogIcon(category: IconCategory.account, name: "ATM", iconData: Icons.atm),
  "qr_code_2": CoinLogIcon(category: IconCategory.account, name: "QR Payment", iconData: Icons.qr_code_2),
  "contactless": CoinLogIcon(category: IconCategory.account, name: "Contactless", iconData: Icons.contactless),
  "commute": CoinLogIcon(category: IconCategory.account, name: "Transit Card", iconData: Icons.commute),
  "card_membership": CoinLogIcon(category: IconCategory.account, name: "Membership", iconData: Icons.card_membership),
  "loyalty": CoinLogIcon(category: IconCategory.account, name: "Points", iconData: Icons.loyalty),
  "person": CoinLogIcon(category: IconCategory.account, name: "Personal", iconData: Icons.person),
  "group": CoinLogIcon(category: IconCategory.account, name: "Joint", iconData: Icons.group),
  "business_center": CoinLogIcon(category: IconCategory.account, name: "Business", iconData: Icons.business_center),
  "request_quote": CoinLogIcon(category: IconCategory.account, name: "Loan", iconData: Icons.request_quote),

  "savings": CoinLogIcon(category: IconCategory.investment, name: "Savings", iconData: Icons.savings),
  "lock_clock": CoinLogIcon(category: IconCategory.investment, name: "Deposit", iconData: Icons.lock_clock),
  "trending_up": CoinLogIcon(category: IconCategory.investment, name: "Investment", iconData: Icons.trending_up),
  "candlestick_chart": CoinLogIcon(category: IconCategory.investment, name: "Stocks", iconData: Icons.candlestick_chart),
  "pie_chart": CoinLogIcon(category: IconCategory.investment, name: "Mutual Fund", iconData: Icons.pie_chart),
  "currency_bitcoin": CoinLogIcon(category: IconCategory.investment, name: "Crypto", iconData: Icons.currency_bitcoin),
  "currency_exchange": CoinLogIcon(category: IconCategory.investment, name: "Exchange", iconData: Icons.currency_exchange),
  "diamond": CoinLogIcon(category: IconCategory.investment, name: "Valuables", iconData: Icons.diamond),
  "home_work": CoinLogIcon(category: IconCategory.investment, name: "Property", iconData: Icons.home_work),
  "elderly": CoinLogIcon(category: IconCategory.investment, name: "Retirement", iconData: Icons.elderly),
  "school": CoinLogIcon(category: IconCategory.investment, name: "Education", iconData: Icons.school),
  "flight": CoinLogIcon(category: IconCategory.investment, name: "Travel Fund", iconData: Icons.flight),
  "umbrella": CoinLogIcon(category: IconCategory.investment, name: "Emergency", iconData: Icons.umbrella),
  "shield": CoinLogIcon(category: IconCategory.investment, name: "Insurance", iconData: Icons.shield),
  "flag": CoinLogIcon(category: IconCategory.investment, name: "Goal", iconData: Icons.flag),
};

IconData getTransactionCategoryIconData(String? iconKey) {
  if (transactionCategoryIconMap[iconKey] != null) {
    return transactionCategoryIconMap[iconKey]!.iconData;
  }
  return Icons.image_not_supported;
}

IconData getAccountIconData(String iconKey) {
  if (accountIconMap[iconKey] != null) {
    return accountIconMap[iconKey]!.iconData;
  }
  return Icons.image_not_supported;
}

Map<IconCategory, List<Map<String,CoinLogIcon>>> getGroupedIcons(Map<String, CoinLogIcon> coinLogIconMap) {
  Map<IconCategory, List<Map<String,CoinLogIcon>>> groupedIcons = {};
  coinLogIconMap.forEach((key, value) {
    groupedIcons.putIfAbsent(value.category, () => []).add({key: value});
  });
  return groupedIcons;
}