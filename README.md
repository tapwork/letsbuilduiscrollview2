# Let's build UIScrollView
A simple approach to rebuild the UIScrollView, which was a little coding challenge at CocoaHeads Aachen September 26 2019. There is also another approach (I found later) by Ole Begemann https://oleb.net/blog/2014/04/understanding-uiscrollview/ I can't explain it better. So check out his blog post.

The trick behind both variants: a scroll view is just a view whose `bounds.origin` moves. `contentOffset` *is* `bounds.origin`, so all subviews move without touching their frames.

The app has three tabs to compare them side by side:

| Tab | What | File |
| --- | --- | --- |
| 2019 | The original from the challenge, unchanged | `ScrollView/ViewController.swift` |
| Physics | Second variant (2026) with real scroll physics | `ScrollView/PhysicsScrollView.swift`, `ScrollView/ScrollPhysics.swift` |
| UIScrollView | Apple's, as the reference | `ScrollView/DemoViewControllers.swift` |

## The second variant

The 2019 version animates the fling with a `CABasicAnimation` on `bounds`. That looks fine until you touch the content mid-fling: the animation is removed, the model value is still the start, so the content jumps back and then (completion block) jumps to the target. The fling also takes 2.5 s no matter how fast you swipe, stops hard at the edge, and only works vertically.

The second variant drives the offset itself from a `CADisplayLink`, so there is never an animation to remove:

- **Stop anywhere:** a finger down stops the motion, the content stays exactly where it is.
- **Rubber band:** beyond the edge the content follows the finger less and less: `(1 − 1 / (x · 0.55 / d + 1)) · d`.
  Grabbing content that is already beyond the edge uses the inverse, so it doesn't jump either.
- **Deceleration like UIScrollView:** the velocity keeps 0.998 per millisecond (`DecelerationRate.normal`).
  Integrated exactly, so 60 Hz and 120 Hz end at the same place: `offset + v / 1000 · r / (1 − r)`.
- **Bounce:** a fling that runs out of content keeps its speed beyond the edge, and a critically damped spring brings it back.
- **Both axes**, each only when there is more content than space.

`ScrollPhysics.swift` has no UIKit, so the physics can be tested as plain Swift.
