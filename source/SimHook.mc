import Toybox.Lang;

// Simulator hooks. Normal builds get these empty stubs; tools/sim/inject.jungle
// excludes them (:no_inject) and adds tools/sim/inject/SimInject.mc, which feeds
// PhoneLink a fixed list of calls so the overlay can be screenshotted without a phone.
(:no_inject)
function simInjectStart() as Void {
}

(:no_inject)
function simInjectTick() as Void {
}
