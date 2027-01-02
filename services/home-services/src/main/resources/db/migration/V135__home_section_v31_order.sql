-- The common Home layout follows the block order of Figma V3.1 (frames 127:102836 and 127:102892): popular, repeat, offers,
-- masters, seasonal. A common layout an operator has saved, and every city layout, is left as it is.
UPDATE home_section s
SET position = v.position
FROM (VALUES ('banners', 1), ('categories', 2), ('popular', 3), ('repeat', 4), ('offers', 5), ('masters', 6), ('seasonal', 7),
             ('recommended', 8), ('recent', 9), ('new', 10)) AS v (section_key, position)
WHERE s.city IS NULL AND s.section_key = v.section_key
  AND NOT EXISTS (SELECT 1 FROM home_section e WHERE e.city IS NULL AND e.updated_by IS NOT NULL);
