/// A value that is pulled to its target and may overshoot a little.
class Spring {
  Spring(this.stiffness, this.damping, [this.value = 0]) : target = value;

  final double stiffness, damping;
  double value, target;
  double speed = 0;

  void step(double dt) {
    speed += (-stiffness * (value - target) - damping * speed) * dt;
    value += speed * dt;
  }

  void jump(double to) {
    value = target = to;
    speed = 0;
  }

  bool get atRest => (value - target).abs() < .002 && speed.abs() < .01;
}
