// Display hello world
var display = require("display");
display.setTextSize(2);
display.setTextColor(display.color(255, 255, 255));
display.drawString("Hello World!", 10, 10);

// Blink LED
var notification = require("notification");
notification.blink(3000);

// Get device info
var device = require("device");
const deviceName = device.getName();
const batteryLevel = device.getBatteryCharge();
console.log(`Device: ${deviceName}, Battery: ${batteryLevel}%`);
