/// What the client assumes about the service area until the server says otherwise.
library;

/// City queried before the profile's city is known; also the city shown by the `city` string.
const defaultCitySlug = 'almaty';

/// Wall-clock offset of the service city (Asia/Almaty, no daylight saving).
const serviceCityUtcOffset = Duration(hours: 5);

/// [serviceCityUtcOffset] as written on the wire, used until a slots answer states the server's own offset.
const serviceCityOffsetSuffix = '+05:00';

/// How many days ahead, today included, the visit date pickers offer.
const bookingWindowDays = 14;
