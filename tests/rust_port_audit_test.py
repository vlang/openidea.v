"""Behavioral regressions for the source audit's V declaration scanner."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from audit_rust_ports import scan, v_symbols


class VLifetimeInventoryTests(unittest.TestCase):
    def test_lifetime_bound_struct_return_and_constructor_keep_native_bodies(self):
        source = """module fixture
pub struct Invocation['a] {
    client &'a Client
}
pub fn new_invocation['a](client &'a Client) Invocation['a] {
    return Invocation['a]{client: client}
}
pub fn (invocation &Invocation) project() ?Project {
    return invocation.client.project()
}
"""
        symbols = {symbol["symbol"]: symbol for symbol in v_symbols(source)}
        self.assertIn("Invocation", symbols)
        self.assertTrue(symbols["new_invocation"]["has_body"])
        self.assertTrue(symbols["Invocation.project"]["has_body"])
        self.assertIn("Invocation['a]", symbols["new_invocation"]["body"])

    def test_array_strings_are_not_lifetimes(self):
        source = """module fixture
fn labels() []string {
    return ['key', 'a]', 'two words']
}
"""
        tokens, _ = scan(source, "v")
        self.assertEqual([token.text for token in tokens if token.kind == "literal"],
                         ["'key'", "'a]'", "'two words'"])
        self.assertEqual([symbol["symbol"] for symbol in v_symbols(source)], ["labels"])


if __name__ == "__main__":
    unittest.main()
