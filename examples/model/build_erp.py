#!/usr/bin/env python3
"""Builds the ERP database that the programs of the model track read (docs/tutorial/model/).

Usage: PROTOBASE_REPO=<proto_db checkout at v2.0.0rc6> python3 examples/model/build_erp.py <space directory>

PROTOBASE_REPO names a checkout (or an export) of proto_db at the tag v2.0.0rc6; it defaults to ../ProtoBase
beside this repository, as for tests/run_tests.sh. The builder runs proto_db from that checkout and imports the
ERP's registry modules from its examples/tutorial (erp_model, erp_sales, erp_unknown, erp_pricing) and the statements of
its docs/kit/semantic/erp_experiment.py; nothing of proto_db is copied here. It refuses another proto_db
release and a space directory that already holds files.

The space holds one database, "erp", in nine commits after the empty one: the four modules installed
(one commit each), the data (one commit, attributed to a CRM import), a contact's move to another company and
the second quote sent to her (two commits, attributed to the sales team), Ann's review of deal 1 (one commit,
attributed to her), and the accepted statements of
erp_experiment.STATEMENTS (one commit, attributed to a glossary review), including what "sales" means in each
business unit (qualified definitions of erp.SalesOrder.total), the defined concept
erp.BusinessUnit.booked_sales, and what each code of erp.SalesOrder.state means; the same commit accepts one
migration, the rename of erp.Product.sku to code.
Every value is fixed in this file, so two builds hold the same data (cell names carry a random identity; the
programs find cells through the model, never by name).

The data, by what the chapters need:
- M0: Ann (login 'ann') owns four deals, the four of proto_db's own chapter 0: 12000 at 'proposal'
  (probability 0.5), 3000 'won' (1), 8000 'lost' (0) and 5000 'lead' (the default, 0.1). Her pipeline
  (every deal that is not lost) is 20000; the open deals alone are 17000; their expected value is 6500.
  Bob (login 'bob') owns one deal, so that Ann is found by her login, not by being the only user.
- M1: three customer companies with sales orders in both business units and in every state, with lines,
  invoices for the orders that were fulfilled, and the statements above.
- M2: the CRM import wrote deal 1 at 'qualified' (probability 0.3); the next commit, Ann's review, moved it
  to 'proposal' (0.5), so the same entity, in the same cell, reads two ways in two versions. The field
  expected_close of erp_unknown holds a date's text (a str) for deal 1, UNKNOWN for deal 4 (the customer has
  not said), NO_VALUE for the lost deal 3, and nothing for deal 2 (it reads None).
- M3: Pat Doe, a buyer at Northgate Trading, received the first quote for deal 4 (5000, in the CRM import);
  she then moved to Meridian Holdings, and the second quote for deal 4 (4800) was sent to her there. The
  recipient of erp.Quote is bound to a version, so the first quote still reads Pat at Northgate Trading. The
  quotes go to deal 4, never to deal 1, whose cell holds exactly two stored records (M2). Price agreements,
  an identified relationship (erp_pricing): the widget at 29.00 in the price list "2026 USD" from 2026-01-01.
- M5 and M6: the gadget's price in the same list changed in the world: 38.00 from 2026-01-01, superseded from
  2026-07-01 by 39.50 (both written by the CRM import, the second through supersede, so the two agreements
  form one lineage); a query that reads them with no date carries the valid_time_unrestricted caveat. The
  glossary review's commit also accepts the rename of erp.Product.sku to code: every product's stored record
  still holds sku, and a read converts it. Its qualified definitions of erp.SalesOrder.total are the change a
  query asked with since (a version before that commit) reports as definition_changed.
"""
import os
import sys
from datetime import date
from decimal import Decimal

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, os.pardir, os.pardir))
PROTOBASE = os.path.abspath(os.environ.get("PROTOBASE_REPO") or os.path.join(REPO, os.pardir, "ProtoBase"))
sys.path[:0] = [PROTOBASE, os.path.join(PROTOBASE, "examples", "tutorial"),
                os.path.join(PROTOBASE, "docs", "kit", "semantic")]

import proto_db  # noqa: E402

if not os.path.abspath(proto_db.__file__).startswith(os.path.join(PROTOBASE, "")):
    sys.exit(f"build_erp.py: proto_db was imported from {os.path.dirname(proto_db.__file__)}, not from "
             f"PROTOBASE_REPO ({PROTOBASE}); give PROTOBASE_REPO a proto_db checkout at v2.0.0rc6")

if proto_db.__version__ != "2.0.0rc6":
    sys.exit(f"build_erp.py: needs proto_db 2.0.0rc6 at PROTOBASE_REPO ({PROTOBASE}), found {proto_db.__version__}")

from proto_db import NO_VALUE, UNKNOWN, FileStorage, ObjectSpace  # noqa: E402
from proto_db.semantic import semantic  # noqa: E402
from erp_experiment import STATEMENTS  # noqa: E402

DATABASE = "erp"
MAPPING = {"erp_model": "erp_model", "erp_sales": "erp_sales", "erp_unknown": "erp_unknown",
           "erp_pricing": "erp_pricing"}
LOADER = {"agent": "loader", "source": "crm-import"}
REVIEW = {"agent": "ann", "activity": "deal review"}
GLOSSARY = {"agent": "sales-glossary", "activity": "glossary review"}
SALES = {"agent": "sales-team", "activity": "quotes"}

#: Ann's deals: (number, title, customer, amount, stage, probability or None for the default, expected_close or
#: None for no field).
ANN_DEALS = (
    (1, "Northgate supply", "Northgate Trading", "12000", "proposal", "0.5", "2027-03-31"),
    (2, "Meridian renewal", "Meridian Holdings", "3000", "won", "1", None),
    (3, "Polar pilot", "Polar Distribution", "8000", "lost", "0", NO_VALUE),
    (4, "Northgate spares", "Northgate Trading", "5000", "lead", None, UNKNOWN),
)
#: How the CRM import wrote deal 1 before Ann's review moved it to the stage and probability above: (stage,
#: probability).
IMPORTED_DEAL_1 = ("qualified", "0.3")
#: The companies: (type, name, contact person).
COMPANIES = (("erp.Company", "Northgate Trading", "Lena Ruiz"),
             ("erp.KeyAccount", "Meridian Holdings", "Omar Diaz"),
             ("erp.Distributor", "Polar Distribution", "Iris Wolf"))
#: The products: (name, sku).
PRODUCTS = (("widget", "WID-01"), ("gadget", "GAD-01"), ("gizmo", "GIZ-01"))
#: The orders: (number, day, customer, business unit, state, lines as (product, quantity, agreed price)).
ORDERS = (
    (1, date(2026, 1, 12), "Northgate Trading", "Retail", "A", (("gadget", "10", "40.00"), ("gizmo", "5", "25.50"))),
    (2, date(2026, 1, 20), "Northgate Trading", "Retail", "H", (("widget", "8", "30.00"),)),
    (3, date(2026, 2, 3), "Northgate Trading", "Wholesale", "C", (("widget", "100", "27.00"), ("gadget", "50", "36.00"))),
    (4, date(2026, 2, 17), "Northgate Trading", "Wholesale", "X", (("gizmo", "40", "22.00"),)),
    (5, date(2026, 3, 2), "Meridian Holdings", "Retail", "C", (("widget", "12", "31.00"),)),
    (6, date(2026, 3, 16), "Meridian Holdings", "Wholesale", "A", (("gadget", "60", "35.00"),)),
    (7, date(2026, 4, 6), "Polar Distribution", "Wholesale", "C", (("gizmo", "200", "20.00"), ("widget", "80", "26.00"))),
    (8, date(2026, 4, 20), "Polar Distribution", "Retail", "H", (("gadget", "6", "42.00"),)),
)
#: The quotes of deal 4, both sent to Pat Doe: (amount, Pat's company when it was sent).
QUOTES = (("5000", "Northgate Trading"), ("4800", "Meridian Holdings"))
#: The price agreement: (price list, currency code, currency name, product, price, valid from).
AGREEMENT = ("2026 USD", "USD", "US dollar", "widget", "29.00", date(2026, 1, 1))
#: The gadget's price in the same list, which changed in the world: (price, valid from), then the price that
#: succeeds it and the date from which it holds.
GADGET_AGREEMENT = ("38.00", date(2026, 1, 1))
GADGET_SUCCESSOR = ("39.50", date(2026, 7, 1))
#: The migration the glossary review accepts: the product's field sku is renamed (op, subject, new name, reason).
RENAME_SKU = ("rename", "erp.Product.sku", "code", "a product code is not a stock-keeping unit in every warehouse")
#: The orders that were invoiced: the ones active or closed, neither on hold nor cancelled.
INVOICED_STATES = ("A", "C")


def _populate(tr) -> None:
    s = semantic(tr)
    ann = s.create("erp.User", login="ann", name="Ann Lee")
    bob = s.create("erp.User", login="bob", name="Bob Stone")
    units = {"Retail": s.create("erp.BusinessUnit", name="Retail", sales_basis="invoices"),
             "Wholesale": s.create("erp.BusinessUnit", name="Wholesale", sales_basis="orders")}
    companies, contacts = {}, {}
    for type_name, name, person in COMPANIES:
        companies[name] = s.create(type_name, name=name)
        contacts[name] = s.create("erp.Person", name=person, company=name)
    deals = []
    for number, title, customer, amount, stage, probability, close in ANN_DEALS:
        fields = {"number": number, "title": title, "amount": Decimal(amount), "stage": stage, "owner": ann,
                  "contact": contacts[customer]}
        if probability is not None:
            fields["probability"] = Decimal(probability)
        if number == 1:
            fields["stage"], fields["probability"] = IMPORTED_DEAL_1[0], Decimal(IMPORTED_DEAL_1[1])
        if close is not None:
            fields["expected_close"] = close
        deals.append(s.create("erp.Opportunity", **fields))
    s.create("erp.Opportunity", number=5, title="Polar restock", amount=Decimal("7000"), stage="qualified",
             probability=Decimal("0.3"), owner=bob, contact=contacts["Polar Distribution"])
    products = {name: s.create("erp.Product", name=name, sku=sku) for name, sku in PRODUCTS}
    opportunity_of = {"Northgate Trading": deals[0], "Meridian Holdings": deals[1], "Polar Distribution": deals[2]}
    for number, day, customer, unit, state, lines in ORDERS:
        order = s.create("erp.SalesOrder", number=number, date=day, state=state, customer=companies[customer],
                         contact=contacts[customer], opportunity=opportunity_of[customer],
                         business_unit=units[unit])
        for product, quantity, price in lines:
            s.relate("erp.OrderLine", order=order, product=products[product], quantity=Decimal(quantity),
                     agreed_price=Decimal(price))
        if state in INVOICED_STATES:
            s.create("erp.Invoice", number=1000 + number, date=day, amount=s.get(order).total, order=order,
                     business_unit=units[unit])
    list_name, code, currency_name, product, price, valid_from = AGREEMENT
    currency = s.create("erp.Currency", code=code, name=currency_name)
    price_list = s.create("erp.PriceList", name=list_name, currency=currency)
    s.relate("erp.PriceAgreement", price_list=price_list, product=products[product], price=Decimal(price),
             valid_from=valid_from)
    gadget = s.relate("erp.PriceAgreement", price_list=price_list, product=products["gadget"],
                      price=Decimal(GADGET_AGREEMENT[0]), valid_from=GADGET_AGREEMENT[1])
    s.supersede(gadget.entity, GADGET_SUCCESSOR[1], price=Decimal(GADGET_SUCCESSOR[0]))
    pat = s.create("erp.Person", name="Pat Doe", company=QUOTES[0][1])
    s.relate("erp.Quote", opportunity=deals[3], recipient=pat, amount=Decimal(QUOTES[0][0]))


def _deal_4_and_pat(s):
    deal = s.query({"from": ["extent", "erp.Opportunity"], "where": ["==", ["attr", "number"], ["const", 4]]},
                   members=True)["members"]
    pat = s.query({"from": ["extent", "erp.Person"], "where": ["==", ["attr", "name"], ["const", "Pat Doe"]]},
                  members=True)["members"]
    assert len(deal) == 1 and len(pat) == 1
    return deal[0], pat[0]


def _pat_moves(tr) -> None:
    s = semantic(tr)
    _, pat = _deal_4_and_pat(s)
    s.update(pat.entity, company=QUOTES[1][1])


def _second_quote(tr) -> None:
    s = semantic(tr)
    deal, pat = _deal_4_and_pat(s)
    s.relate("erp.Quote", opportunity=deal.entity, recipient=pat.entity, amount=Decimal(QUOTES[1][0]))


def _review_deal_1(tr) -> None:
    s = semantic(tr)
    found = s.query({"from": ["extent", "erp.Opportunity"], "where": ["==", ["attr", "number"], ["const", 1]]},
                    members=True)["members"]
    number, _, _, _, stage, probability, _ = ANN_DEALS[0]
    assert number == 1 and len(found) == 1
    s.update(found[0].entity, stage=stage, probability=Decimal(probability))


def _accept_statements(tr) -> None:
    s = semantic(tr)
    for kind, subject, value, qualifiers in STATEMENTS:
        s.accept(s.propose(kind, subject, value, qualifiers=qualifiers))
    op, subject, name, reason = RENAME_SKU
    s.accept(s.declare_migration(op, subject, to={"name": name}), reason=reason)


def build(space_path: str) -> None:
    """Create the space at ``space_path`` with the database ``erp`` described in the module docstring."""
    if os.path.isdir(space_path) and os.listdir(space_path):
        sys.exit(f"build_erp.py: {space_path} is not empty; give a new directory")
    space = ObjectSpace(FileStorage(space_path), modules_mapping=MAPPING)
    try:
        db = space.new_database(DATABASE)
        for name in MAPPING:
            db.run(lambda tr, name=name: tr.install_module(name))
        db.run(_populate, attribution=LOADER)
        db.run(_pat_moves, attribution=SALES)
        db.run(_second_quote, attribution=SALES)
        db.run(_review_deal_1, attribution=REVIEW)
        db.run(_accept_statements, attribution=GLOSSARY)
    finally:
        space.close()


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__.split("\n\n")[1])
    build(sys.argv[1])
    print(f"build_erp.py: database {DATABASE!r} written to {sys.argv[1]}")
