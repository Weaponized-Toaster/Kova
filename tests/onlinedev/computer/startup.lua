fs.delete("/kova")
fs.delete("/startup.lua")
shell.run("wget https://raw.githubusercontent.com/Weaponized-Toaster/Kova/main/Installer.lua")
shell.run("Installer.lua dev")
