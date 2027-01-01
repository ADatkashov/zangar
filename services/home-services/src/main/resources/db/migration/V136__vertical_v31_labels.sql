-- The names and lines of the two directions follow Figma V3.1 (frames 127:102912, 127:107784, 127:110161). A direction
-- whose texts were changed in Control keeps them; switching it on or off does not count as changing them.
UPDATE vertical
SET title_ru = 'Дом и ремонт', title_kk = 'Үй және жөндеу', title_en = 'Home & repair',
    subtitle_ru = 'Сантехника, электрика, уборка', subtitle_kk = 'Сантехника, электрика, тазалау',
    subtitle_en = 'Plumbing, electrical, cleaning'
WHERE code = 'home_services' AND title_ru = 'Услуги для дома' AND title_kk = 'Үй қызметтері' AND title_en = 'Home services'
  AND subtitle_ru = 'Мастера для ремонта и ухода за домом' AND subtitle_kk = 'Үйді жөндеу мен күтуге арналған шеберлер'
  AND subtitle_en = 'Professionals for home repair and care';
UPDATE vertical
SET subtitle_ru = 'Волосы, ногти, брови', subtitle_kk = 'Шаш, тырнақ, қас', subtitle_en = 'Hair, nails, brows'
WHERE code = 'beauty' AND subtitle_ru = 'Салоны и специалисты красоты' AND subtitle_kk = 'Салондар мен сұлулық мамандары'
  AND subtitle_en = 'Salons and beauty specialists';
