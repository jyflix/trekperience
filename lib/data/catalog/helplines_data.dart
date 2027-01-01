import '../../domain/models/helpline.dart';

const List<Helpline> helplines = [
  Helpline(
    name: 'Emergency',
    number: '112',
    detail: 'Police, fire and ambulance. Works from any network in range.',
  ),
  Helpline(name: 'Ambulance', number: '108', detail: 'Free ambulance service.'),
  Helpline(
    name: 'Tourist helpline',
    number: '1363',
    detail: 'Ministry of Tourism, day and night, in several languages.',
  ),
  Helpline(
    name: 'State disaster control room',
    number: '1070',
    detail: 'Landslides, cloudbursts and road closures.',
    states: ['Uttarakhand', 'Himachal Pradesh'],
  ),
];
