pragma Singleton

import Quickshell

// Which controls take the keyboard (Tab, Space, arrows): those inside an item
// that declares `keyboardNav: true`. Only the settings window does, so a click
// in the bar, the control center or the lockscreen never moves focus onto a
// button. Used as a binding, it follows the item when it is reparented.
Singleton {
    function inside(item) {
        for (let p = item; p; p = p.parent)
            if (p.keyboardNav === true)
                return true;
        return false;
    }
}
