"""Tests for the pure title-matching logic in film_matcher (no network, no data/)."""

import unittest

from movienight.film_matcher import (
    candidate_slugs,
    normalize_title,
    slugify_title,
    strip_edition_modifiers,
    titles_match,
)
from movienight.unwatched import films_match


class NormalizeTitleTest(unittest.TestCase):
    def test_drops_brackets_parens_and_leading_article(self):
        self.assertEqual(normalize_title("The Thing (1982) [1080p]"), "thing")

    def test_drops_edition_words(self):
        for title in (
            "Brazil Director's Cut",
            "Brazil Directors Cut",
            "Brazil Remastered",
            "Brazil Extended",
            "Brazil Theatrical",
            "Brazil Unrated",
            "Brazil Uncut",
            "Brazil Special Edition",
            "Brazil Final Cut",
            "Brazil Criterion",
        ):
            with self.subTest(title=title):
                self.assertEqual(normalize_title(title), "brazil")

    def test_roman_numerals_become_digits(self):
        self.assertEqual(normalize_title("Rocky II"), "rocky 2")
        self.assertEqual(normalize_title("Rocky IV"), normalize_title("Rocky 4"))
        self.assertEqual(normalize_title("Saw VIII"), "saw 8")

    def test_roman_numerals_only_match_whole_words(self):
        self.assertEqual(normalize_title("Vivarium"), "vivarium")

    def test_punctuation_and_spacing(self):
        self.assertEqual(
            normalize_title("  Mission: Impossible - Fallout!  "), "mission impossible fallout"
        )
        self.assertEqual(normalize_title("Don't Look Now"), "dont look now")


class TitlesMatchTest(unittest.TestCase):
    def test_same_title_same_year(self):
        matched, score = titles_match("Heat", "Heat", 1995, 1995)
        self.assertTrue(matched)
        self.assertEqual(score, 100)

    def test_year_may_differ_by_one(self):
        self.assertTrue(titles_match("Parasite", "Parasite", 2019, 2020)[0])

    def test_remake_two_or_more_years_apart_is_a_different_film(self):
        self.assertEqual(titles_match("The Thing", "The Thing", 1982, 2011), (False, 0.0))

    def test_missing_year_does_not_block_a_match(self):
        self.assertTrue(titles_match("Heat", "Heat", 1995, None)[0])
        self.assertTrue(titles_match("Heat", "Heat", None, None)[0])

    def test_edition_and_article_differences_still_match(self):
        self.assertTrue(titles_match("Blade Runner (Final Cut)", "Blade Runner", 1982, 1982)[0])
        self.assertTrue(titles_match("The Lighthouse", "Lighthouse", 2019, 2019)[0])

    def test_word_order_is_ignored(self):
        self.assertTrue(titles_match("Kill Bill Vol 1", "Vol 1 Kill Bill", 2003, 2003)[0])

    def test_different_titles_do_not_match(self):
        self.assertFalse(titles_match("Heat", "Ronin", 1995, 1995)[0])
        self.assertFalse(titles_match("Alien", "Prometheus", 1979, 1979)[0])


class FilmsMatchTest(unittest.TestCase):
    """unwatched's dict wrapper must agree with titles_match."""

    def test_matches_on_title_and_year(self):
        self.assertTrue(
            films_match({"title": "Heat", "year": 1995}, {"title": "Heat", "year": 1995})
        )
        self.assertTrue(films_match({"title": "Heat"}, {"title": "Heat", "year": 1995}))

    def test_rejects_distant_years(self):
        self.assertFalse(
            films_match({"title": "The Thing", "year": 1982}, {"title": "The Thing", "year": 2011})
        )

    def test_uses_the_shared_edition_list(self):
        self.assertTrue(
            films_match(
                {"title": "Das Boot Uncut", "year": 1981}, {"title": "Das Boot", "year": 1981}
            )
        )


class SlugTest(unittest.TestCase):
    def test_slugify_follows_letterboxd_convention(self):
        self.assertEqual(slugify_title("All The President's Men"), "all-the-presidents-men")
        self.assertEqual(slugify_title("Amélie"), "amelie")
        self.assertEqual(
            slugify_title("Mission: Impossible – Fallout"), "mission-impossible-fallout"
        )

    def test_strip_edition_modifiers_is_case_insensitive_and_whole_word(self):
        self.assertEqual(strip_edition_modifiers("Apocalypse Now REDUX"), "Apocalypse Now")
        self.assertEqual(strip_edition_modifiers("Blade Runner Final Cut"), "Blade Runner")
        self.assertEqual(strip_edition_modifiers("Improper Conduct"), "Improper Conduct")

    def test_candidate_slugs_bare_before_year_suffixed(self):
        self.assertEqual(
            candidate_slugs("Blade Runner Final Cut", 1982), ["blade-runner", "blade-runner-1982"]
        )
        self.assertEqual(candidate_slugs("Heat", None), ["heat"])

    def test_candidate_slugs_tries_each_side_of_an_aka(self):
        self.assertEqual(
            candidate_slugs("Léon AKA The Professional", None),
            ["leon-aka-the-professional", "leon", "the-professional"],
        )

    def test_candidate_slugs_of_nothing_is_empty(self):
        self.assertEqual(candidate_slugs("", 1999), [])


if __name__ == "__main__":
    unittest.main()
