import { injectable } from "tsyringe";
import { ServiceFee } from "../../entities/serviceFee.js";
import { ServiceFeeRepository } from "../../repositories/serviceFeeRepository.js";

@injectable()
export class ServiceFeeService {
  constructor(private serviceFeeRepository: ServiceFeeRepository) {}

  public async getServiceFees(workspaceId: string): Promise<ServiceFee[]> {
    return this.serviceFeeRepository.findAllByWorkspace(workspaceId);
  }
}
