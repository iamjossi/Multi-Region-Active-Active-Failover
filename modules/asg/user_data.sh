#!/bin/bash
set -Eeuo pipefail

# ==================================================
# IAMJOSSI E-COMMERCE - USER DATA
# Amazon Linux 2023
# Flask + Gunicorn + DynamoDB
# ==================================================

exec > >(tee -a /var/log/user-data.log) 2>&1

echo "=================================================="
echo "IAMJOSSI BOOTSTRAP STARTED: $(date)"
echo "=================================================="

# Terraform template variables
REGION="${region}"
TABLE_NAME="${table_name}"

export AWS_REGION="$REGION"
export TABLE_NAME="$TABLE_NAME"

# ==================================================
# 1. INSTALL SYSTEM PACKAGES
# ==================================================

echo "Installing Python packages..."

for attempt in 1 2 3; do
    if dnf install -y python3 python3-pip; then
        break
    fi

    echo "DNF installation attempt $attempt failed."

    if [ "$attempt" -eq 3 ]; then
        echo "ERROR: Could not install Python."
        exit 1
    fi

    sleep 10
done

# ==================================================
# 2. CREATE APPLICATION ENVIRONMENT
# ==================================================

echo "Creating application directory..."

mkdir -p /opt/iamjossi
mkdir -p /var/log

python3 -m venv /opt/iamjossi/venv

echo "Installing Python dependencies..."

for attempt in 1 2 3; do
    if /opt/iamjossi/venv/bin/pip install --upgrade pip &&
       /opt/iamjossi/venv/bin/pip install flask boto3 gunicorn; then
        break
    fi

    echo "Pip installation attempt $attempt failed."

    if [ "$attempt" -eq 3 ]; then
        echo "ERROR: Could not install Python dependencies."
        exit 1
    fi

    sleep 10
done

# ==================================================
# 3. CREATE FLASK APPLICATION
# ==================================================

echo "Creating Flask application..."

cat > /opt/iamjossi/app.py <<'PYTHON'
from flask import Flask, jsonify, request
from decimal import Decimal
import boto3
import os
import uuid
import time
import logging

app = Flask(__name__)

REGION = os.environ["AWS_REGION"]
TABLE_NAME = os.environ["TABLE_NAME"]

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s"
)

logger = logging.getLogger(__name__)

# ==================================================
# PRODUCT CATALOGUE
# ==================================================

PRODUCTS = [
    {
        "id": "1",
        "name": "Cloud Hoodie",
        "price": 49.99,
        "old_price": 69.99,
        "category": "Apparel",
        "img": "https://images.unsplash.com/photo-1556821840-3a63f95609a7?w=600&q=80",
        "desc": "Premium heavyweight hoodie.",
        "badge": "BEST SELLER",
        "rating": 4.9,
        "stock": 24
    },
    {
        "id": "2",
        "name": "IAMJOSSI Sneakers",
        "price": 129.00,
        "old_price": 159.00,
        "category": "Footwear",
        "img": "https://images.unsplash.com/photo-1542291026-7eec264c27ff?w=600&q=80",
        "desc": "Lightweight runner.",
        "badge": "NEW",
        "rating": 4.8,
        "stock": 18
    },
    {
        "id": "3",
        "name": "DevOps Backpack",
        "price": 89.00,
        "old_price": 110.00,
        "category": "Accessories",
        "img": "https://images.unsplash.com/photo-1553062407-98eeb64c6a62?w=600&q=80",
        "desc": "15 inch laptop, waterproof.",
        "badge": "-20%",
        "rating": 4.9,
        "stock": 32
    },
    {
        "id": "4",
        "name": "Wireless Headphones",
        "price": 199.00,
        "old_price": 249.00,
        "category": "Tech",
        "img": "https://images.unsplash.com/photo-1505740420928-5e560c06d30e?w=600&q=80",
        "desc": "Noise-cancelling.",
        "badge": "HOT",
        "rating": 4.7,
        "stock": 12
    },
    {
        "id": "5",
        "name": "Smart Watch",
        "price": 249.00,
        "old_price": 299.00,
        "category": "Tech",
        "img": "https://images.unsplash.com/photo-1523275335684-37898b6baf30?w=600&q=80",
        "desc": "Track deploys.",
        "badge": "NEW",
        "rating": 4.8,
        "stock": 15
    },
    {
        "id": "6",
        "name": "Minimal Sunglasses",
        "price": 79.00,
        "old_price": 99.00,
        "category": "Accessories",
        "img": "https://images.unsplash.com/photo-1572635196237-14b3f281503f?w=600&q=80",
        "desc": "UV400.",
        "badge": "",
        "rating": 4.6,
        "stock": 40
    },
    {
        "id": "7",
        "name": "Leather Wallet",
        "price": 59.00,
        "old_price": 75.00,
        "category": "Accessories",
        "img": "https://images.unsplash.com/photo-1627123424574-724758594e93?w=600&q=80",
        "desc": "Full-grain leather.",
        "badge": "",
        "rating": 4.9,
        "stock": 50
    },
    {
        "id": "8",
        "name": "Mechanical Keyboard",
        "price": 149.00,
        "old_price": 179.00,
        "category": "Tech",
        "img": "https://images.unsplash.com/photo-1587829741301-dc798b83add3?w=600&q=80",
        "desc": "Hot-swappable.",
        "badge": "BEST SELLER",
        "rating": 4.9,
        "stock": 20
    }
]

PRODUCT_LOOKUP = {
    product["id"]: product for product in PRODUCTS
}


# ==================================================
# DYNAMODB CONNECTION
# ==================================================

def get_table():
    dynamodb = boto3.resource(
        "dynamodb",
        region_name=REGION
    )

    return dynamodb.Table(TABLE_NAME)


# ==================================================
# STOREFRONT
# ==================================================

@app.route("/")
def home():

    return """
<!DOCTYPE html>
<html lang="en">

<head>

<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">

<title>IAMJOSSI - Shop</title>

<style>

* {
    box-sizing: border-box;
}

body {
    font-family: system-ui, Arial, sans-serif;
    margin: 0;
    background: #f6f6f6;
    color: #111;
}

header {
    position: sticky;
    top: 0;
    z-index: 10;
    background: #111;
    color: white;
    padding: 14px 20px;
    display: flex;
    justify-content: space-between;
    align-items: center;
}

header button {
    background: white;
    color: #111;
    border: 0;
    padding: 10px 16px;
    border-radius: 999px;
    font-weight: 700;
    cursor: pointer;
}

.hero {
    background: #111;
    color: white;
    padding: 40px 20px;
    text-align: center;
}

.hero h1 {
    margin: 0;
    font-size: 32px;
}

.hero p {
    opacity: .8;
}

.grid {
    display: grid;
    grid-template-columns: repeat(
        auto-fill,
        minmax(240px, 1fr)
    );
    gap: 16px;
    padding: 20px;
    max-width: 1100px;
    margin: 0 auto;
}

.card {
    background: white;
    border-radius: 16px;
    overflow: hidden;
    box-shadow: 0 2px 12px rgba(0,0,0,.08);
}

.card img {
    width: 100%;
    height: 200px;
    object-fit: cover;
    display: block;
}

.card .pad {
    padding: 14px;
}

.card h3 {
    margin: 6px 0;
}

.card p {
    margin: 4px 0;
    color: #555;
}

.price {
    font-size: 20px;
    font-weight: 800;
}

.old {
    text-decoration: line-through;
    color: #999;
    font-size: 14px;
    font-weight: 400;
}

.badge {
    display: inline-block;
    background: #ffe600;
    padding: 4px 8px;
    border-radius: 999px;
    font-size: 12px;
    font-weight: 700;
}

.add {
    width: 100%;
    margin-top: 10px;
    padding: 12px;
    border: 0;
    border-radius: 10px;
    background: #111;
    color: white;
    font-weight: 700;
    cursor: pointer;
}

.overlay {
    position: fixed;
    inset: 0;
    background: rgba(0,0,0,.4);
    display: none;
    z-index: 20;
}

.overlay.open {
    display: block;
}

.drawer {
    position: fixed;
    top: 0;
    right: 0;
    width: 360px;
    max-width: 92vw;
    height: 100%;
    background: white;
    z-index: 30;
    transform: translateX(100%);
    transition: .3s;
    display: flex;
    flex-direction: column;
    box-shadow: -10px 0 30px rgba(0,0,0,.2);
}

.drawer.open {
    transform: translateX(0);
}

.drawer-head {
    padding: 16px;
    border-bottom: 1px solid #eee;
    display: flex;
    justify-content: space-between;
    align-items: center;
}

.drawer-body {
    padding: 16px;
    flex: 1;
    overflow: auto;
}

.drawer-foot {
    padding: 16px;
    border-top: 1px solid #eee;
}

.item {
    display: flex;
    gap: 10px;
    padding: 10px 0;
    border-bottom: 1px solid #f0f0f0;
    align-items: center;
}

.item img {
    width: 60px;
    height: 60px;
    object-fit: cover;
    border-radius: 10px;
}

.item-info {
    flex: 1;
}

.qty {
    display: flex;
    align-items: center;
    gap: 8px;
    margin-top: 6px;
    flex-wrap: wrap;
}

.qty button {
    min-width: 28px;
    height: 28px;
    border-radius: 50%;
    border: 1px solid #ddd;
    background: white;
    cursor: pointer;
}

.save {
    width: 100%;
    padding: 14px;
    border: 0;
    border-radius: 12px;
    background: #111;
    color: white;
    font-weight: 800;
    cursor: pointer;
    font-size: 16px;
}

.save:disabled {
    opacity: .5;
    cursor: not-allowed;
}

.msg {
    margin-top: 10px;
    font-size: 14px;
    text-align: center;
    overflow-wrap: anywhere;
}

</style>

</head>

<body>

<header>

    <div><b>IAMJOSSI</b> &nbsp; Shop</div>

    <button id="open-cart">
        Cart (<span id="cart-count">0</span>)
    </button>

</header>

<div class="hero">

    <h1>Shop — Cloud Native Essentials</h1>

    <p>Fast. Secure. Served from your nearest region.</p>

    <p id="region-label" style="font-size:13px;opacity:.7"></p>

</div>

<div class="grid" id="grid">
    Loading products...
</div>

<div class="overlay" id="overlay"></div>

<div class="drawer" id="drawer">

    <div class="drawer-head">

        <h2 style="margin:0">Your Cart</h2>

        <button
            id="close-cart"
            style="border:0;background:#f0f0f0;width:32px;height:32px;border-radius:50%;cursor:pointer">
            X
        </button>

    </div>

    <div class="drawer-body" id="cart-items">
        Your cart is empty.
    </div>

    <div class="drawer-foot">

        <div style="display:flex;justify-content:space-between;font-size:18px;font-weight:800;margin-bottom:12px">

            <span>Total</span>

            <span id="cart-total">$0.00</span>

        </div>

        <button class="save" id="save-btn" disabled>
            Save Order to DynamoDB
        </button>

        <div class="msg" id="save-msg"></div>

        <button
            id="clear-cart"
            style="width:100%;margin-top:8px;padding:10px;border:1px solid #ddd;background:white;border-radius:10px;cursor:pointer">
            Clear Cart
        </button>

    </div>

</div>

<script>

var PRODUCTS = [];
var cart = {};

var grid = document.getElementById("grid");
var drawer = document.getElementById("drawer");
var overlay = document.getElementById("overlay");
var cartItems = document.getElementById("cart-items");
var cartCount = document.getElementById("cart-count");
var cartTotal = document.getElementById("cart-total");
var saveButton = document.getElementById("save-btn");
var saveMessage = document.getElementById("save-msg");


function money(value) {
    return "$" + Number(value).toFixed(2);
}


function openDrawer() {
    drawer.classList.add("open");
    overlay.classList.add("open");
}


function closeDrawer() {
    drawer.classList.remove("open");
    overlay.classList.remove("open");
}


function findProduct(id) {
    return PRODUCTS.find(function(product) {
        return product.id === id;
    });
}


// ==================================================
// LOAD PRODUCTS
// ==================================================

async function loadProducts() {

    try {

        var response = await fetch("/api/products");

        if (!response.ok) {
            throw new Error("Could not load products.");
        }

        PRODUCTS = await response.json();

        var html = "";

        PRODUCTS.forEach(function(product) {

            html +=
                '<div class="card">' +

                    '<img src="' + product.img + '" alt="' + product.name + '">' +

                    '<div class="pad">' +

                        (product.badge
                            ? '<span class="badge">' + product.badge + '</span>'
                            : '') +

                        '<h3>' + product.name + '</h3>' +

                        '<p>' + product.desc + '</p>' +

                        '<p>' +
                            product.category +
                            ' | Rating ' + product.rating +
                            ' | Stock ' + product.stock +
                        '</p>' +

                        '<p class="price">' +
                            money(product.price) +
                            ' <span class="old">' +
                            money(product.old_price) +
                            '</span>' +
                        '</p>' +

                        '<button class="add" data-add="' + product.id + '">' +
                            'Add to Cart' +
                        '</button>' +

                    '</div>' +

                '</div>';

        });

        grid.innerHTML = html;

        document.getElementById("region-label").innerText =
            "Products loaded: " + PRODUCTS.length;

    } catch (error) {

        console.error(error);

        grid.innerText =
            "Unable to load products. Please refresh the page.";
    }
}


// ==================================================
// CART OPERATIONS
// ==================================================

function addToCart(id) {

    var product = findProduct(id);

    if (!product) return;

    cart[id] = (cart[id] || 0) + 1;

    renderCart();
    openDrawer();
}


function changeQty(id, delta) {

    if (!cart[id]) return;

    cart[id] += delta;

    if (cart[id] <= 0) {
        delete cart[id];
    }

    renderCart();
}


function removeItem(id) {

    delete cart[id];

    renderCart();
}


function clearCart() {

    cart = {};

    renderCart();
}


// ==================================================
// RENDER CART
// ==================================================

function renderCart() {

    var ids = Object.keys(cart);
    var total = 0;
    var count = 0;

    if (ids.length === 0) {

        cartItems.innerHTML = "Your cart is empty.";

        cartTotal.innerText = "$0.00";
        cartCount.innerText = "0";

        saveButton.disabled = true;
        saveMessage.innerText = "";

        return;
    }

    var html = "";

    ids.forEach(function(id) {

        var product = findProduct(id);

        if (!product) return;

        var quantity = cart[id];
        var lineTotal = product.price * quantity;

        total += lineTotal;
        count += quantity;

        html +=

            '<div class="item">' +

                '<img src="' + product.img + '" alt="' + product.name + '">' +

                '<div class="item-info">' +

                    '<b>' + product.name + '</b>' +

                    '<div>' + money(product.price) + ' each</div>' +

                    '<div class="qty">' +

                        '<button data-minus="' + id + '">-</button>' +

                        '<span>' + quantity + '</span>' +

                        '<button data-plus="' + id + '">+</button>' +

                        '<button data-remove="' + id + '" style="border:0;background:none;color:#999">' +
                            'Remove' +
                        '</button>' +

                    '</div>' +

                '</div>' +

                '<div><b>' + money(lineTotal) + '</b></div>' +

            '</div>';

    });

    cartItems.innerHTML = html;

    cartTotal.innerText = money(total);
    cartCount.innerText = String(count);

    saveButton.disabled = false;
    saveMessage.innerText = "";
}


// ==================================================
// SAVE ORDER
// ==================================================

async function saveOrder() {

    var ids = Object.keys(cart);

    if (ids.length === 0) return;

    saveButton.disabled = true;
    saveButton.innerText = "Saving...";
    saveMessage.innerText = "";

    // Send product IDs and quantities only.
    // The server calculates the actual prices and total.

    var quantities = {};

    ids.forEach(function(id) {
        quantities[id] = cart[id];
    });

    try {

        var response = await fetch("/api/checkout", {

            method: "POST",

            headers: {
                "Content-Type": "application/json"
            },

            body: JSON.stringify({
                quantities: quantities
            })

        });

        var data = await response.json();

        if (!response.ok || !data.saved) {
            throw new Error(data.error || "Order could not be saved.");
        }

        saveMessage.innerText =
            "Saved! Order " + data.order_id +
            " in " + data.region;

        saveMessage.style.color = "green";

        cart = {};

        renderCart();

    } catch (error) {

        saveMessage.innerText =
            "Failed to save: " + error.message;

        saveMessage.style.color = "red";

    } finally {

        saveButton.disabled =
            Object.keys(cart).length === 0;

        saveButton.innerText =
            "Save Order to DynamoDB";
    }
}


// ==================================================
// EVENT LISTENERS
// ==================================================

grid.addEventListener("click", function(event) {

    var button = event.target.closest("[data-add]");

    if (button) {
        addToCart(button.dataset.add);
    }

});


cartItems.addEventListener("click", function(event) {

    var button = event.target.closest("button");

    if (!button) return;

    if (button.dataset.minus) {
        changeQty(button.dataset.minus, -1);
    }

    if (button.dataset.plus) {
        changeQty(button.dataset.plus, 1);
    }

    if (button.dataset.remove) {
        removeItem(button.dataset.remove);
    }

});


document.getElementById("open-cart")
    .addEventListener("click", openDrawer);

document.getElementById("close-cart")
    .addEventListener("click", closeDrawer);

document.getElementById("clear-cart")
    .addEventListener("click", clearCart);

document.getElementById("save-btn")
    .addEventListener("click", saveOrder);

overlay.addEventListener("click", closeDrawer);


// Initial page load
loadProducts();
renderCart();

</script>

</body>
</html>
"""


# ==================================================
# HEALTH CHECK
# ==================================================

@app.route("/health")
def health():

    return jsonify({
        "status": "healthy",
        "application": "iamjossi-shop",
        "region": REGION
    }), 200


# ==================================================
# PRODUCTS API
# ==================================================

@app.route("/api/products")
def products():

    return jsonify(PRODUCTS)


# ==================================================
# CHECKOUT API - DYNAMODB
# ==================================================

@app.route("/api/checkout", methods=["POST"])
def checkout():

    try:

        data = request.get_json(silent=True) or {}

        quantities = data.get("quantities", {})

        if not isinstance(quantities, dict) or not quantities:

            return jsonify({
                "saved": False,
                "error": "Your cart is empty or invalid."
            }), 400

        order_items = {}
        order_total = Decimal("0.00")

        for product_id, quantity in quantities.items():

            product = PRODUCT_LOOKUP.get(str(product_id))

            if product is None:

                return jsonify({
                    "saved": False,
                    "error": "Invalid product."
                }), 400

            if isinstance(quantity, bool) or not isinstance(quantity, int):

                return jsonify({
                    "saved": False,
                    "error": "Invalid quantity."
                }), 400

            if quantity < 1 or quantity > 100:

                return jsonify({
                    "saved": False,
                    "error": "Quantity must be between 1 and 100."
                }), 400

            # Convert prices to Decimal for DynamoDB.
            unit_price = Decimal(str(product["price"]))

            line_total = unit_price * quantity

            order_items[str(product_id)] = {

                "name": product["name"],

                "price": unit_price,

                "quantity": quantity,

                "line_total": line_total
            }

            order_total += line_total

        order_id = "order-" + str(uuid.uuid4())

        order = {

            "id": order_id,

            "items": order_items,

            "total": order_total,

            "region": REGION,

            "created_at": int(time.time()),

            "status": "PLACED"
        }

        table = get_table()

        table.put_item(Item=order)

        logger.info("Order saved: %s", order_id)

        return jsonify({

            "saved": True,

            "order_id": order_id,

            "region": REGION,

            "total": str(order_total)

        }), 200

    except Exception:

        logger.exception("Checkout failed")

        return jsonify({

            "saved": False,

            "error": "Order could not be saved. Check application logs."

        }), 500


# ==================================================
# LOCAL DEVELOPMENT ENTRY POINT
# Gunicorn is used by systemd in this deployment.
# ==================================================

if __name__ == "__main__":

    app.run(
        host="0.0.0.0",
        port=80
    )
PYTHON

# ==================================================
# 4. CREATE ENVIRONMENT FILE
# ==================================================

echo "Creating application environment file..."

cat > /etc/iamjossi.env <<EOF
AWS_REGION=$REGION
TABLE_NAME=$TABLE_NAME
PYTHONUNBUFFERED=1
EOF

chmod 600 /etc/iamjossi.env

# ==================================================
# 5. CREATE SYSTEMD SERVICE
# ==================================================

echo "Creating systemd service..."

cat > /etc/systemd/system/iamjossi.service <<'SERVICE'
[Unit]
Description=IAMJOSSI E-commerce Application
Wants=network-online.target
After=network-online.target

[Service]
Type=simple

User=root
WorkingDirectory=/opt/iamjossi

EnvironmentFile=/etc/iamjossi.env

ExecStart=/opt/iamjossi/venv/bin/gunicorn --workers 2 --bind 0.0.0.0:80 --access-logfile - --error-logfile - app:app

Restart=always
RestartSec=5

StandardOutput=append:/var/log/app.log
StandardError=append:/var/log/app.log

[Install]
WantedBy=multi-user.target
SERVICE

# ==================================================
# 6. ENABLE AND START APPLICATION
# ==================================================

echo "Starting IAMJOSSI application..."

systemctl daemon-reload
systemctl enable iamjossi.service
systemctl restart iamjossi.service

# ==================================================
# 7. VERIFY APPLICATION
# ==================================================

echo "Waiting for application health check..."

HEALTHY=0

for attempt in $(seq 1 30); do

    if curl --fail --silent --show-error \
        --max-time 3 \
        http://127.0.0.1:80/health; then

        echo
        echo "Application health check passed."

        HEALTHY=1

        break
    fi

    echo "Waiting for application... attempt $attempt"

    sleep 5

done

if [ "$HEALTHY" -ne 1 ]; then

    echo "ERROR: Application did not become healthy."

    systemctl status iamjossi.service --no-pager || true

    journalctl -u iamjossi.service -n 100 --no-pager || true

    exit 1

fi

# ==================================================
# 8. VERIFY PRODUCTS API
# ==================================================

echo "Checking product API..."

curl --fail --silent --show-error \
    http://127.0.0.1:80/api/products

echo
echo

echo "=================================================="
echo "IAMJOSSI BOOTSTRAP COMPLETED: $(date)"
echo "=================================================="
