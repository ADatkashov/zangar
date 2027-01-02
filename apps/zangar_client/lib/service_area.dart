/// What the client assumes about the service area until the server says otherwise.
library;

/// City queried before the profile's city is known; also the city shown by the `city` string.
const defaultCitySlug = 'almaty';

/// How many days ahead, today included, the visit date pickers offer.
const bookingWindowDays = 14;

/// Days of the checkout day strip, today included: as far ahead as the server books (60 days).
const bookingHorizonDays = 61;
