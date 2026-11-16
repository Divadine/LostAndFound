
import 'package:lost_and_found/repository/Auth_repository.dart';
import 'package:lost_and_found/models/authmodels/pincode_details_model.dart';


class AddressControllers {
  final AuthRepository authRepository;
  AddressControllers({required this.authRepository});

  Future<PinCodeDetailsModel?> getAddressByPincode(String pincode) async {
    final response = await authRepository.getAddressByPinCode( pinCode: pincode);

    if (response.status == 1) {

      return response.data;
    }
    return null;
  }


}