import '../models/geo_location.dart';

class City {
  final String name;
  final String country;
  final double latitude;
  final double longitude;
  final String timeZoneName;

  const City(this.name, this.country, this.latitude, this.longitude,
      this.timeZoneName);

  String get label => '$name, $country';

  GeoLocation toLocation() => GeoLocation(
        latitude: latitude,
        longitude: longitude,
        name: name,
        timeZoneName: timeZoneName,
        source: LocationSource.manual,
      );
}

/// Bundled so the app works fully offline. Coordinates are city centres.
const List<City> kCities = [
  City('Karachi', 'Pakistan', 24.8607, 67.0011, 'Asia/Karachi'),
  City('Lahore', 'Pakistan', 31.5204, 74.3587, 'Asia/Karachi'),
  City('Islamabad', 'Pakistan', 33.6844, 73.0479, 'Asia/Karachi'),
  City('Rawalpindi', 'Pakistan', 33.5651, 73.0169, 'Asia/Karachi'),
  City('Peshawar', 'Pakistan', 34.0151, 71.5249, 'Asia/Karachi'),
  City('Quetta', 'Pakistan', 30.1798, 66.975, 'Asia/Karachi'),
  City('Faisalabad', 'Pakistan', 31.4504, 73.135, 'Asia/Karachi'),
  City('Multan', 'Pakistan', 30.1575, 71.5249, 'Asia/Karachi'),
  City('Hyderabad', 'Pakistan', 25.396, 68.3578, 'Asia/Karachi'),
  City('Delhi', 'India', 28.6139, 77.209, 'Asia/Kolkata'),
  City('Mumbai', 'India', 19.076, 72.8777, 'Asia/Kolkata'),
  City('Kolkata', 'India', 22.5726, 88.3639, 'Asia/Kolkata'),
  City('Bengaluru', 'India', 12.9716, 77.5946, 'Asia/Kolkata'),
  City('Dhaka', 'Bangladesh', 23.8103, 90.4125, 'Asia/Dhaka'),
  City('Kathmandu', 'Nepal', 27.7172, 85.324, 'Asia/Kathmandu'),
  City('Colombo', 'Sri Lanka', 6.9271, 79.8612, 'Asia/Colombo'),
  City('Kabul', 'Afghanistan', 34.5553, 69.2075, 'Asia/Kabul'),
  City('Tashkent', 'Uzbekistan', 41.2995, 69.2401, 'Asia/Tashkent'),
  City('Almaty', 'Kazakhstan', 43.222, 76.8512, 'Asia/Almaty'),
  City('Dubai', 'UAE', 25.2048, 55.2708, 'Asia/Dubai'),
  City('Riyadh', 'Saudi Arabia', 24.7136, 46.6753, 'Asia/Riyadh'),
  City('Mecca', 'Saudi Arabia', 21.3891, 39.8579, 'Asia/Riyadh'),
  City('Doha', 'Qatar', 25.2854, 51.531, 'Asia/Qatar'),
  City('Tehran', 'Iran', 35.6892, 51.389, 'Asia/Tehran'),
  City('Istanbul', 'Turkey', 41.0082, 28.9784, 'Europe/Istanbul'),
  City('Cairo', 'Egypt', 30.0444, 31.2357, 'Africa/Cairo'),
  City('London', 'United Kingdom', 51.5074, -0.1278, 'Europe/London'),
  City('Dublin', 'Ireland', 53.3498, -6.2603, 'Europe/Dublin'),
  City('Paris', 'France', 48.8566, 2.3522, 'Europe/Paris'),
  City('Berlin', 'Germany', 52.52, 13.405, 'Europe/Berlin'),
  City('Amsterdam', 'Netherlands', 52.3676, 4.9041, 'Europe/Amsterdam'),
  City('Madrid', 'Spain', 40.4168, -3.7038, 'Europe/Madrid'),
  City('Rome', 'Italy', 41.9028, 12.4964, 'Europe/Rome'),
  City('Athens', 'Greece', 37.9838, 23.7275, 'Europe/Athens'),
  City('Moscow', 'Russia', 55.7558, 37.6173, 'Europe/Moscow'),
  City('Reykjavik', 'Iceland', 64.1466, -21.9426, 'Atlantic/Reykjavik'),
  City('New York', 'USA', 40.7128, -74.006, 'America/New_York'),
  City('Chicago', 'USA', 41.8781, -87.6298, 'America/Chicago'),
  City('Los Angeles', 'USA', 34.0522, -118.2437, 'America/Los_Angeles'),
  City('Anchorage', 'USA', 61.2181, -149.9003, 'America/Anchorage'),
  City('Honolulu', 'USA', 21.3099, -157.8581, 'Pacific/Honolulu'),
  City('Toronto', 'Canada', 43.6532, -79.3832, 'America/Toronto'),
  City('Vancouver', 'Canada', 49.2827, -123.1207, 'America/Vancouver'),
  City('Mexico City', 'Mexico', 19.4326, -99.1332, 'America/Mexico_City'),
  City('Bogotá', 'Colombia', 4.711, -74.0721, 'America/Bogota'),
  City('Lima', 'Peru', -12.0464, -77.0428, 'America/Lima'),
  City('São Paulo', 'Brazil', -23.5505, -46.6333, 'America/Sao_Paulo'),
  City('Buenos Aires', 'Argentina', -34.6037, -58.3816, 'America/Argentina/Buenos_Aires'),
  City('Santiago', 'Chile', -33.4489, -70.6693, 'America/Santiago'),
  City('Lagos', 'Nigeria', 6.5244, 3.3792, 'Africa/Lagos'),
  City('Nairobi', 'Kenya', -1.2921, 36.8219, 'Africa/Nairobi'),
  City('Addis Ababa', 'Ethiopia', 9.03, 38.74, 'Africa/Addis_Ababa'),
  City('Casablanca', 'Morocco', 33.5731, -7.5898, 'Africa/Casablanca'),
  City('Johannesburg', 'South Africa', -26.2041, 28.0473, 'Africa/Johannesburg'),
  City('Cape Town', 'South Africa', -33.9249, 18.4241, 'Africa/Johannesburg'),
  City('Tokyo', 'Japan', 35.6762, 139.6503, 'Asia/Tokyo'),
  City('Seoul', 'South Korea', 37.5665, 126.978, 'Asia/Seoul'),
  City('Beijing', 'China', 39.9042, 116.4074, 'Asia/Shanghai'),
  City('Shanghai', 'China', 31.2304, 121.4737, 'Asia/Shanghai'),
  City('Hong Kong', 'China', 22.3193, 114.1694, 'Asia/Hong_Kong'),
  City('Singapore', 'Singapore', 1.3521, 103.8198, 'Asia/Singapore'),
  City('Kuala Lumpur', 'Malaysia', 3.139, 101.6869, 'Asia/Kuala_Lumpur'),
  City('Bangkok', 'Thailand', 13.7563, 100.5018, 'Asia/Bangkok'),
  City('Jakarta', 'Indonesia', -6.2088, 106.8456, 'Asia/Jakarta'),
  City('Manila', 'Philippines', 14.5995, 120.9842, 'Asia/Manila'),
  City('Sydney', 'Australia', -33.8688, 151.2093, 'Australia/Sydney'),
  City('Melbourne', 'Australia', -37.8136, 144.9631, 'Australia/Melbourne'),
  City('Perth', 'Australia', -31.9505, 115.8605, 'Australia/Perth'),
  City('Auckland', 'New Zealand', -36.8485, 174.7633, 'Pacific/Auckland'),
];

/// Case-insensitive match on city or country name.
List<City> searchCities(String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return kCities;
  return kCities
      .where((c) =>
          c.name.toLowerCase().contains(q) ||
          c.country.toLowerCase().contains(q))
      .toList();
}
