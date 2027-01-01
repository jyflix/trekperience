import '../../domain/models/helpline.dart';

const List<Helpline> helplines = [
  Helpline(
    name: 'Emergency',
    numbers: ['112'],
    detail: 'Police, fire and ambulance. Works from any network in range.',
    allDay: true,
  ),
  Helpline(name: 'Ambulance', numbers: ['108'], detail: 'Free ambulance service.', allDay: true),
  Helpline(
    name: 'Tourist helpline',
    numbers: ['1363'],
    detail: 'Ministry of Tourism, in several languages.',
    allDay: true,
  ),
  Helpline(
    name: 'State disaster control room',
    numbers: ['1070'],
    detail: 'Landslides, cloudbursts and road closures.',
    states: ['Uttarakhand', 'Himachal Pradesh'],
  ),
];
